# Gestor de Tarefas — Projeto de Integração DevOps

Projeto da disciplina **Integração DevOps** (Ciência da Computação, CEUB, 2026_2 —
Prof. Danilo Silva).

| Fase | Tema | Status |
|------|------|--------|
| **A1** (09/09/2026) | Integração Contínua (CI) e Conteinerização Inicial | ✅ entregue |
| **A2** (04/11/2026) | Infraestrutura como Código (IaC) e Entrega Contínua (CD) | ✅ implementada (este README) |
| **A3** (09/12/2026) | Pipeline DevSecOps completo e Observabilidade | ✅ entregue (veja [Entregas da A3](#entregas-da-a3-marco-3)) |

## O que é

Uma aplicação simples de lista de tarefas (API + interface web), criada para
demonstrar o ciclo DevOps completo: repositório organizado, testes automáticos,
pipeline de CI, imagem Docker, orquestração com Docker Compose, entrega contínua
em um registry com deploy automático em homologação, gestão de segredos,
versionamento semântico e rollback.

## Stack e requisitos do produto

| Requisito do enunciado       | Onde está no projeto                                       |
|------------------------------|------------------------------------------------------------|
| a. Código-fonte              | `src/` — API em Express (Node.js 20)                       |
| b. Interface para interação  | `src/public/` — página web que consome a API               |
| c. Banco de dados            | SQLite (`better-sqlite3`), schema em `src/db.js`           |

## Arquitetura (A2)

```
 dev ──PR──▶ main ──push──▶ GitHub Actions
                              │
                ┌─────────────┴─────────────┐
                ▼                           ▼
          test (Jest)  ──▶  docker (build + compose + smoke test)
                                            │
                                            ▼
                              publish ──▶ GHCR  ghcr.io/<usuario>/<repo>:<versão>
                                            │
                                            ▼
                         deploy-staging (docker compose, ambiente "staging")
                                            │
                              (tag vX.Y.Z)  ▼
                                      GitHub Release

  Algo deu errado?  Actions ▶ Rollback ▶ informar a versão anterior
```

## Entregas da A1 (Marco 1)

- ✅ **Repositório Git estruturado**: trunk-based (ver `CONTRIBUTING.md`), `main`
  protegida (`docs/CONFIGURACAO_GITHUB.md`), commits no padrão
  [Conventional Commits](https://www.conventionalcommits.org/pt-br/).
- ✅ **Código-fonte com testes automatizados**: Jest + Supertest em `tests/`.
- ✅ **Pipeline de CI**: job `test` roda a cada push/PR na `main`.

## Entregas da A2 (Marco 2)

| Entrega esperada                           | Onde está                                                              |
|--------------------------------------------|------------------------------------------------------------------------|
| **Dockerfile otimizado**                   | `Dockerfile` — multi-stage, usuário não-root, `HEALTHCHECK`, cache de camadas |
| **Orquestração local (Docker Compose)**    | `docker-compose.yml` — app + volume persistente do banco, healthcheck  |
| **Pipeline de CD automatizado**            | `.github/workflows/ci.yml` — jobs `publish` (GHCR) e `deploy-staging`  |
| **Gestão segura de configurações/segredos**| GitHub Secrets (`APP_SECRET`, `GITHUB_TOKEN`), `.env` ignorado pelo git, `.env.example` |
| **Versionamento semântico e rollback**     | tags `vX.Y.Z` → imagem `X.Y.Z` + Release; workflow `rollback.yml`; `docs/ROLLBACK.md` |

## Entregas da A3 (Marco 3)

| Entrega esperada                                   | Onde está                                                                                  |
|----------------------------------------------------|--------------------------------------------------------------------------------------------|
| **Pipeline DevSecOps** (SAST + dependências + contêiner) | `.github/workflows/ci.yml` — jobs `sast` (CodeQL), `scan-deps` e `scan-image` (Trivy)  |
| **Observabilidade e telemetria** (logs, métricas, Grafana) | `src/metrics.js`, `docker-compose.observability.yml`, `observability/`             |
| **Documentação técnica**                           | este README: arquitetura, pipeline, execução local, riscos e post-mortem                   |
| **Apresentação e live demo**                       | seção [Live demo](#live-demo) abaixo                                                       |

### Arquitetura da solução

```mermaid
flowchart LR
  DEV["Desenvolvedor"] -->|"PR / push"| GH["GitHub"]
  GH --> CI["GitHub Actions<br/>CI + DevSecOps + CD"]
  CI -->|"imagem versionada"| GHCR[("GHCR")]
  GHCR --> STG["Deploy em staging<br/>(Docker Compose)"]

  subgraph STACK["Stack local / homologação (Docker Compose)"]
    APP["Gestor de Tarefas<br/>Express + SQLite :3000"]
    PROM["Prometheus :9090"]
    PT["Promtail"]
    LOKI["Loki :3100"]
    GRAF["Grafana :3001<br/>dashboard"]
    APP -->|"/metrics"| PROM
    APP -->|"logs JSON no stdout"| PT
    PT --> LOKI
    PROM --> GRAF
    LOKI --> GRAF
  end
  GHCR -.->|"deploy-local.sh"| APP
```

### Diagrama do pipeline

```mermaid
flowchart LR
  C["Commit / PR"] --> T["test<br/>Jest"]
  C --> S["sast<br/>CodeQL"]
  C --> D["scan-deps<br/>Trivy"]
  C --> I["scan-image<br/>Trivy"]
  T --> K["docker<br/>build + Compose + smoke test"]
  K --> P["publish<br/>imagem no GHCR"]
  S --> P
  D --> P
  I --> P
  P --> ST["deploy-staging<br/>+ smoke test"]
  ST --> R["release<br/>só em tag vX.Y.Z"]
  ST -. "algo deu errado" .-> RB["workflow Rollback"]
```

| Etapa            | Job              | Ferramenta                  | O que verifica                                                                 | Critério                                              |
|------------------|------------------|-----------------------------|--------------------------------------------------------------------------------|-------------------------------------------------------|
| Testes           | `test`           | Jest + Supertest            | comportamento da API                                                           | falha reprova                                         |
| Build + Compose  | `docker`         | Docker Compose + smoke test | imagem sobe, `/health`, API e **rotas que o front-end realmente chama**        | falha reprova                                         |
| **SAST**         | `sast`           | CodeQL (`security-extended`)| vulnerabilidades no código-fonte (injeção, XSS, uso inseguro de APIs…)         | achados em *Security → Code scanning*                 |
| **Dependências** | `scan-deps`      | Trivy (`fs`)                | CVEs nas dependências de produção (`package-lock.json`) e segredos no código   | relatório HIGH+CRITICAL; **reprova com CRITICAL**     |
| **Contêiner**    | `scan-image`     | Trivy (`image`)             | CVEs no SO base e nas bibliotecas da imagem final                              | relatório HIGH+CRITICAL; **reprova com CRITICAL**     |
| Publicação       | `publish`        | buildx + GHCR               | só roda se **todas** as etapas anteriores passarem (`needs`)                   | —                                                     |
| Deploy           | `deploy-staging` | Compose + smoke test        | a versão publicada é a que está no ar                                          | falha reprova                                         |

Os gates de segurança usam `ignore-unfixed` (não reprovam por falha que ainda não tem correção
publicada). O relatório completo de HIGH e CRITICAL fica sempre visível no log do job.

### Segurança aplicada (DevSecOps)

- **Shift-left:** CodeQL e Trivy rodam já no Pull Request, antes do merge. Como a `main` é protegida,
  nada entra sem passar por eles.
- **Segredos:** nenhum valor sensível no código. `APP_SECRET` fica nos Secrets do ambiente `staging`,
  o login no registry usa o `GITHUB_TOKEN` automático, e o Trivy ainda procura segredos esquecidos no repositório.
- **Cadeia de suprimentos:** a action do Trivy é fixada pelo **hash do commit** (e não só pela tag),
  para que uma tag adulterada não execute código estranho na pipeline; as permissões do workflow são
  mínimas (`contents: read`; só o `sast` recebe `security-events: write`).
- **Achado real tratado:** antes de ligar o gate, a auditoria das dependências de produção
  (`npm audit`, mesma base de avisos usada pelo Trivy) encontrou 3 vulnerabilidades, todas transitivas do
  Express: `proxy-addr` (**crítica**, GHSA-jqcg-44mw-7w3h), `body-parser` (**alta**, GHSA-27r3-jxmh-p828) e
  `qs` (moderada). Foram corrigidas com `npm audit fix` — só atualizações de *patch*, apenas o
  `package-lock.json` mudou e os testes seguem verdes. Restam 2 avisos **moderados** do `qs` embutido no
  Express, ainda sem versão corrigida: risco aceito e monitorado (abaixo do gate).

- **Achado real na imagem do contêiner:** o `scan-image` (Trivy) reprovou o PR por 2 vulnerabilidades
  **críticas** no npm embutido na imagem base `node:20-alpine`: `cross-spawn` 7.0.3 (CVE-2026-137199) e
  `tar` 6.2.1 (CVE-2026-59873). O npm não é usado em execução (o contêiner roda só `node src/app.js`),
  então o `Dockerfile` passou a removê-lo do estágio final. O gate voltou a ficar verde, sem ser relaxado.

### Observabilidade e telemetria

A aplicação é instrumentada e envia **métricas** e **logs**:

- **Métricas (Prometheus):** `GET /metrics` expõe, via `prom-client`, a latência das requisições
  (histograma), o tráfego (contador por método, rota e status), os erros (status 4xx/5xx), CPU e memória do
  processo e a versão em execução (`app_info{version}`).
- **Logs (Loki):** uma linha JSON por requisição no stdout (método, caminho, status, duração), coletada pelo
  Promtail e enviada ao Loki.
- **Dashboard (Grafana):** provisionado como código em `observability/grafana/dashboards/gestor.json`, com
  7 painéis: *Versão no ar*, *Latência (p50/p95)*, *Tráfego por status*, *Taxa de erros (4xx/5xx)*,
  *CPU*, *Memória* e *Logs da aplicação*.

### Rodando com observabilidade

```bash
cp .env.example .env
docker compose -f docker-compose.yml -f docker-compose.observability.yml up --build -d
bash scripts/gerar-trafego.sh http://localhost:3000 120   # gera tráfego e alguns erros de propósito
```

| Serviço             | Endereço                       |
|---------------------|--------------------------------|
| Aplicação           | http://localhost:3000          |
| Métricas            | http://localhost:3000/metrics  |
| **Grafana**         | http://localhost:3001          |
| Prometheus          | http://localhost:9090          |

No Grafana o login é automático (modo anônimo, **somente para uso local/demo**).

### Análise de riscos

| # | Risco                                                              | Prob. | Impacto | Mitigação                                                                                     | Situação |
|---|--------------------------------------------------------------------|-------|---------|-----------------------------------------------------------------------------------------------|----------|
| 1 | Dependência vulnerável chegar à produção                           | Média | Alto    | Trivy (gate CRITICAL) + `npm audit`; 3 vulnerabilidades já corrigidas                         | ✅ mitigado |
| 2 | Defeito de front-end que passa nos testes de backend              | Média | Médio   | smoke test sonda as rotas do `script.js`; rollback por versão; dashboard de erros             | ✅ mitigado |
| 3 | Segredo vazar no repositório                                       | Baixa | Alto    | GitHub Secrets, `.env` ignorado pelo git, Trivy `secret`                                      | ✅ mitigado |
| 4 | Imagem base desatualizada — o Node 20 saiu de suporte em abr/2026 | Média | Médio   | Trivy na imagem a cada PR; migrar o `FROM node:20-alpine` para uma LTS vigente               | ⚠️ aberto (planejado) |
| 5 | Ação de terceiros comprometida na pipeline                         | Baixa | Alto    | action do Trivy fixada por hash; permissões mínimas por job                                  | 🔸 parcial (demais actions por tag) |
| 6 | Perda de dados do SQLite                                           | Média | Médio   | volume nomeado persistente; **sem backup automático**                                         | ⚠️ aberto (fora do escopo) |

### Post-mortem simplificado: incidente da v1.1.1

Simulação em staging, sem usuários reais — conduzida como incidente de verdade (detalhes e prints em
[`docs/ROLLBACK.md`](docs/ROLLBACK.md)).

- **Linha do tempo (04/11/2026):** 08:47 deploy da `v1.1.1` em staging (pipeline verde) → a interface
  não carrega a lista de tarefas → 08:49 rollback para a `1.0.0` pelo workflow *Rollback* (job de 13 s).
- **Impacto:** ~2 minutos com a lista de tarefas indisponível na interface; a API continuou saudável.
- **Detecção:** manual, ao abrir a aplicação. Nenhum teste, health check ou alerta acusou o problema.
- **Causa raiz:** o front-end passou a chamar `/api/task` (rota inexistente) em vez de `/api/tasks`.
- **Fatores contribuintes:** os testes cobriam só o backend; o `/health` prova apenas que o servidor sobe;
  não havia teste de contrato front-end ↔ API nem visibilidade de erros em produção.
- **O que funcionou bem:** imagens imutáveis por versão permitiram voltar sem rebuild e sem mexer no código.

| Ação corretiva                                                                                                  | Situação |
|-----------------------------------------------------------------------------------------------------------------|----------|
| `smoke-test.sh` lê o `script.js` servido e sonda cada rota que o front chama (reprova o deploy com `/api/task`) | ✅ feita (A3) |
| Dashboard com taxa de erros 4xx/5xx e logs em tempo real para detectar o problema em segundos                  | ✅ feita (A3) |
| Teste automatizado de interface (E2E, ex.: Playwright)                                                          | ⏳ proposta |

### Live demo

Commit → Testes/SAST → Build/Deploy → Dashboard:

1. **Commit:** em uma branch, alterar a linha do `subtitle` em `src/public/index.html` e abrir o Pull Request.
2. **Testes/SAST:** mostrar os checks do PR (`test`, `docker`, `sast`, `scan-deps`, `scan-image`) e o
   resultado do CodeQL em *Security → Code scanning*.
3. **Build/Deploy:** fazer o merge; acompanhar `publish` → `deploy-staging` na aba *Actions* e anotar a tag
   `sha-xxxxxxx` mostrada no resumo do deploy.
4. **Dashboard:** na stack local (Codespace), `bash scripts/deploy-local.sh sha-xxxxxxx` e
   `bash scripts/gerar-trafego.sh http://localhost:3000 60`; o Grafana (porta 3001) passa a mostrar a nova
   versão e as métricas e logs em tempo real.
5. **Bônus:** executar o workflow *Rollback* e ver a versão anterior voltar no painel *Versão no ar*.

## Rodando localmente

### Sem Docker

```bash
npm install
npm run dev
```

Acesse http://localhost:3000. O banco SQLite é criado em `data.sqlite3` (ignorado
pelo git).

### Com Docker Compose (recomendado)

```bash
cp .env.example .env          # ajuste os valores se quiser (o .env não vai pro git)
docker compose up --build -d
bash scripts/smoke-test.sh    # confere /health e exercita a API
```

Acesse http://localhost:3000 e http://localhost:3000/health (mostra status e versão).

```bash
docker compose logs -f        # acompanhar logs
docker compose down           # derruba, mantendo os dados (volume)
docker compose down -v        # derruba e apaga os dados
```

### Só o Dockerfile

```bash
docker build -t gestor-tarefas-devops --build-arg APP_VERSION=1.0.0 .
docker run -p 3000:3000 -v tasks-data:/data gestor-tarefas-devops
```

## Rodando os testes

```bash
npm test
```

## Configurações e segredos

| Variável       | Para quê                                  | Onde é definida                                   |
|----------------|--------------------------------------------|----------------------------------------------------|
| `PORT`         | porta HTTP da aplicação                    | Dockerfile / compose (padrão `3000`)               |
| `DB_PATH`      | caminho do arquivo SQLite                  | compose (`/data/data.sqlite3`, volume persistente) |
| `APP_VERSION`  | versão exibida em `/health`                | injetada no build (`IMAGE_TAG`)                    |
| `APP_ENV`      | ambiente (`local`, `staging`)              | `.env` local / workflow de deploy                  |
| `APP_SECRET`   | segredo de exemplo da aplicação            | `.env` local (ignorado) / **GitHub Secret** no CD  |

Regras: nenhuma senha ou token fica no código-fonte; o `.env` está no `.gitignore`;
o login no GHCR usa o `GITHUB_TOKEN` automático; o segredo `APP_SECRET` é cadastrado
no ambiente `staging` do GitHub.

## Versionamento e releases

Usamos [Versionamento Semântico](https://semver.org/lang/pt-BR/) (`MAJOR.MINOR.PATCH`):

```bash
git checkout main && git pull
git tag -a v1.0.0 -m "Release 1.0.0"
git push origin v1.0.0
```

O pipeline publica `ghcr.io/<usuario>/<repo>:1.0.0` (e `:1.0`), faz deploy em
staging e cria a GitHub Release. Pushes na `main` publicam `sha-<commit>` e `latest`.

## Rollback

Em caso de falha após um deploy, execute o workflow **Rollback** (aba *Actions*)
informando a versão estável anterior. O procedimento e a simulação documentada
estão em **[`docs/ROLLBACK.md`](docs/ROLLBACK.md)**.

## Estrutura do projeto

```
src/
  app.js              ponto de entrada (sobe o servidor)
  server.js           monta o app Express (separado do listen, para os testes)
  metrics.js          métricas Prometheus e logs JSON por requisição (A3)
  db.js               camada de banco de dados (SQLite)
  routes/tasks.js     rotas da API de tarefas
  public/             interface web (HTML/CSS/JS puro)
tests/                testes de integração (Jest + Supertest)
scripts/smoke-test.sh teste de fumaça usado localmente e no pipeline
scripts/gerar-trafego.sh  gera tráfego (e alguns erros) para o dashboard
scripts/deploy-local.sh   implanta uma tag do GHCR na stack local (demo)
docker-compose.observability.yml  Prometheus, Loki, Promtail e Grafana (A3)
observability/        configuração do Prometheus, Promtail e Grafana (dashboard provisionado)
.github/workflows/
  ci.yml              CI + DevSecOps + CD (testes, SAST, Trivy, build, GHCR, deploy, release)
  rollback.yml        rollback manual para uma versão anterior
Dockerfile            imagem otimizada (multi-stage, não-root, healthcheck)
docker-compose.yml    orquestração local/homologação
.env.example          modelo das variáveis (sem segredos reais)
docs/                 configuração do GitHub, passo a passo da A2, rollback
```

## API

| Método | Rota              | Descrição                                    |
|--------|-------------------|----------------------------------------------|
| GET    | `/health`         | status e versão em execução                  |
| GET    | `/api/tasks`      | lista todas as tarefas                       |
| POST   | `/api/tasks`      | cria uma tarefa (`{ "title": "..." }`)       |
| DELETE | `/api/tasks/:id`  | remove uma tarefa                            |
| PUT    | `/api/tasks/:id`  | **em aberto** — ver abaixo                   |

## Parte em aberto para contribuição

A atualização de tarefa (`PUT /api/tasks/:id`) segue como funcionalidade em aberto
na branch `feature/update-task` (rota e testes já esqueletados). Passo a passo em
**[`docs/TAREFA_ABERTA.md`](docs/TAREFA_ABERTA.md)**.

## Papéis do grupo e como contribuir

Ver **[`CONTRIBUTING.md`](CONTRIBUTING.md)** — estratégia de branches, convenção de
commits, versionamento e divisão de papéis (Desenvolvimento / Qualidade /
Operações-Infraestrutura).

## Configuração do repositório no GitHub

Proteção da `main`, ambientes e segredos: **[`docs/CONFIGURACAO_GITHUB.md`](docs/CONFIGURACAO_GITHUB.md)**.
