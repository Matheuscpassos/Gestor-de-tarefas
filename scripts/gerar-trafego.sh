#!/usr/bin/env bash
# Gera tráfego contra a aplicação para alimentar o dashboard do Grafana.
# Uso: bash scripts/gerar-trafego.sh [URL] [duração em segundos]
#
# Mistura requisições boas com algumas ruins DE PROPÓSITO (rota /api/task, que
# não existe — o mesmo erro do incidente da v1.1.1), para a taxa de erros e os
# logs de warn aparecerem no dashboard.
set -u

URL="${1:-http://localhost:3000}"
DURACAO="${2:-120}"
FIM=$((SECONDS + DURACAO))
N=0

echo "→ Gerando tráfego em $URL por ${DURACAO}s (Ctrl+C para parar)..."
while [ "$SECONDS" -lt "$FIM" ]; do
  N=$((N + 1))
  curl -s -o /dev/null "$URL/api/tasks"
  curl -s -o /dev/null "$URL/health"
  curl -s -o /dev/null "$URL/"

  # a cada 4 ciclos: cria uma tarefa (tráfego de escrita)
  if [ $((N % 4)) -eq 0 ]; then
    curl -s -o /dev/null -X POST "$URL/api/tasks" \
      -H 'Content-Type: application/json' -d "{\"title\":\"tarefa de demonstração $N\"}"
  fi
  # a cada 3 ciclos: chama a rota errada (404 → conta como erro no dashboard)
  if [ $((N % 3)) -eq 0 ]; then
    curl -s -o /dev/null "$URL/api/task"
  fi
  sleep 0.2
done
echo "✔ Tráfego finalizado ($N ciclos)."
