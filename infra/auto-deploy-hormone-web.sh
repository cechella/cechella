#!/bin/bash
# Roda pelo cron a cada 2 min na VM hormone-agent: se a main mudou, publica o site.
# Compila numa cópia separada; o site no ar só é trocado se a compilação der certo.
set -uo pipefail
exec 9>/tmp/hormone-web-deploy.lock
flock -n 9 || exit 0
LOG=~/hormone-deploy.log
cd ~/cechella || exit 1
git fetch -q origin main || exit 0
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] && exit 0
echo "$(date -Is) deploy $(git rev-parse --short origin/main)" >> "$LOG"
git checkout -q -- web/tsconfig.json 2>/dev/null || true
if ! git merge -q --ff-only origin/main >> "$LOG" 2>&1; then
  echo "$(date -Is) ERRO: merge falhou (alterações locais?)" >> "$LOG"; exit 1
fi
cd web
if ! npm ci --no-audit --no-fund >> "$LOG" 2>&1; then echo "$(date -Is) ERRO: npm ci" >> "$LOG"; exit 1; fi
rm -rf .next-novo
if NODE_OPTIONS=--max-old-space-size=3072 NEXT_DIST_DIR=.next-novo npx next build >> "$LOG" 2>&1; then
  rm -rf .next-antigo && mv .next .next-antigo && mv .next-novo .next
  pm2 restart hormone-web --update-env >> "$LOG" 2>&1
  echo "$(date -Is) OK $(git log --oneline -1)" >> "$LOG"
else
  rm -rf .next-novo
  echo "$(date -Is) ERRO: build falhou; site anterior continua no ar" >> "$LOG"
fi
