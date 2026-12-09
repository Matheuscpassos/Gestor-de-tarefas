#!/usr/bin/env bash
# Implanta na stack local uma versão JÁ PUBLICADA no GHCR (a que o pipeline gerou).
# Uso: bash scripts/deploy-local.sh <tag>        ex.: sha-1a2b3c4   ou   1.2.0
#
# Pré-requisito: a imagem do GHCR precisa estar pública (ou você ter feito
# "docker login ghcr.io"). Veja docs/CONFIGURACAO_GITHUB.md.
set -euo pipefail

TAG="${1:?Informe a tag da imagem. Ex.: bash scripts/deploy-local.sh sha-1a2b3c4}"

export IMAGE="ghcr.io/matheuscpassos/gestor-de-tarefas"
export IMAGE_TAG="$TAG"
export APP_ENV="${APP_ENV:-staging}"
export APP_SECRET="${APP_SECRET:-segredo-local-de-demonstracao}"

COMPOSE="docker compose -f docker-compose.yml -f docker-compose.observability.yml"

echo "→ Baixando ${IMAGE}:${IMAGE_TAG} ..."
$COMPOSE pull app

echo "→ Subindo a stack com essa versão ..."
$COMPOSE up -d --no-build

echo "→ Conferindo a versão no ar ..."
bash scripts/smoke-test.sh "http://localhost:${APP_PORT:-3000}" "$TAG"
echo "✔ Versão ${TAG} no ar. Abra o Grafana: http://localhost:3001"
