set -euo pipefail

URL="${1:-http://localhost:3000}"
EXPECTED_VERSION="${2:-}"

echo "→ Aguardando $URL/health ..."
body=""
for i in $(seq 1 30); do
  if body="$(curl -fsS "$URL/health" 2>/dev/null)"; then
    echo "  saudável após $i tentativa(s): $body"
    break
  fi
  body=""
  sleep 2
done

if [ -z "$body" ]; then
  echo "✖ A aplicação não respondeu em /health a tempo." >&2
  exit 1
fi

if [ -n "$EXPECTED_VERSION" ]; then
  if echo "$body" | grep -q "\"version\":\"$EXPECTED_VERSION\""; then
    echo "✔ Versão em execução confere: $EXPECTED_VERSION"
  else
    echo "✖ Versão esperada '$EXPECTED_VERSION', mas /health respondeu: $body" >&2
    exit 1
  fi
fi

echo "→ Testando a API (criar + listar tarefa)..."
curl -fsS -X POST "$URL/api/tasks" \
  -H 'Content-Type: application/json' \
  -d '{"title":"smoke test"}' >/dev/null
curl -fsS "$URL/api/tasks" | grep -q "smoke test"

# Contrato front-end <-> API: lê o script.js que está SENDO SERVIDO e sonda
# cada rota literal que ele chama com fetch("/..."). Foi esse o buraco do
# incidente da v1.1.1 (front chamando /api/task, rota inexistente): a API
# estava saudável, mas a interface quebrava e nada no pipeline percebeu.
echo "→ Conferindo as rotas que o front-end realmente chama (script.js)..."
js="$(curl -fsS "$URL/script.js")"
routes="$(printf '%s\n' "$js" | grep -oE 'fetch\("/[^"]+"' | sed -E 's/^fetch\("//; s/"$//' | sort -u || true)"
if [ -z "$routes" ]; then
  echo "✖ Nenhum fetch(\"/...\") encontrado em script.js — verifique a interface." >&2
  exit 1
fi
for route in $routes; do
  code="$(curl -s -o /dev/null -w '%{http_code}' "$URL$route")"
  if [ "$code" != "200" ]; then
    echo "✖ O front-end chama $route, mas a API respondeu HTTP $code." >&2
    exit 1
  fi
  echo "  ✔ $route → HTTP $code"
done

echo "✔ Smoke test OK"
