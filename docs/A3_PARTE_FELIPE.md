# A3 — Parte do Felipe (observabilidade) — passo a passo curto

Tudo já está pronto neste zip, nos caminhos certos. Você só coloca no projeto, roda e abre o PR.

**Antes de tudo:** espere o Matheus mergear o PR `feat/devsecops` (aprove-o) — os dois mexem no `package-lock.json`.

## 1. Abrir o Codespace
Repositório → **Code → Codespaces → Create codespace on main**.

## 2. Colocar os arquivos
1. Arraste o zip `A3-Parte-do-Felipe.zip` para o painel de arquivos do Codespace (lado esquerdo).
2. No terminal:
```bash
git checkout -b feat/observabilidade
unzip -o A3-Parte-do-Felipe.zip && rm A3-Parte-do-Felipe.zip
npm install prom-client
npm test
```
`npm test` deve passar tudo. (`src/server.js` já vem com `/metrics` ligado.)

## 3. Subir a stack e ver o Grafana
```bash
cp .env.example .env && echo "APP_SECRET=demo-local-123" >> .env
docker compose -f docker-compose.yml -f docker-compose.observability.yml up --build -d
bash scripts/gerar-trafego.sh http://localhost:3000 120
```
Aba **Ports** → abra a porta **3001** (Grafana; o dashboard "Gestor de Tarefas" já abre sozinho).

Confira: latência, tráfego, erros 4xx/5xx, CPU, memória e logs com dados.

| Problema | Solução |
|---|---|
| Painéis vazios | rode o `gerar-trafego.sh` de novo |
| Logs vazios | `docker compose -f docker-compose.yml -f docker-compose.observability.yml logs promtail` |
| `/metrics` 404 | refaça com `--build` |
| Target DOWN | abra a porta 9090 → Status → Targets |

## 4. Abrir o PR
```bash
git add -A
git commit -m "feat(observabilidade): metricas, logs JSON, Loki e dashboard Grafana"
git push -u origin feat/observabilidade
```
Abra o PR para `main` e peça aprovação ao Matheus.

## 5. Demo (ensaiem uma vez)
1. Grafana aberto com tráfego rodando.
2. Mudar o `subtitle` em `src/public/index.html` → PR → merge.
3. Mostrar na aba Actions: testes → CodeQL → Trivy → build → deploy.
4. `bash scripts/deploy-local.sh <tag>` e mostrar a versão mudando no painel.
5. Mostrar os 404 no painel de erros e nos logs.

Dica: o Codespace hiberna e a cota grátis é limitada — ligue só na hora de usar. Se o `deploy-local.sh` não baixar a imagem, deixe o pacote do GHCR público.
