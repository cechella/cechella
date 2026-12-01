#!/bin/bash
# Roda pelo cron a cada 2 min na VM hormone-agent: se a main mudou, publica o site.
# Compila numa cópia separada; o site no ar só é trocado se a compilação der certo.
# Avisa o resultado no WhatsApp do responsável (DEPLOY_AVISO_TELEFONE em ~/.hormone-cron.env).
set -uo pipefail
exec 9>/tmp/hormone-web-deploy.lock
flock -n 9 || exit 0
LOG=~/hormone-deploy.log
[ -f ~/.hormone-cron.env ] && . ~/.hormone-cron.env

avisar() {
  local fone="${DEPLOY_AVISO_TELEFONE:-}" zi zt
  [ -z "$fone" ] && return 0
  zi=$(grep -E '^ZAPI_INSTANCE=' ~/cechella/ana-master/.env | cut -d= -f2- | tr -d '"'\')
  zt=$(grep -E '^ZAPI_TOKEN=' ~/cechella/ana-master/.env | cut -d= -f2- | tr -d '"'\')
  curl -s -m 20 -o /dev/null -X POST "http://127.0.0.1:3001/zapi/instances/$zi/token/$zt/send-text" \
    -H 'Content-Type: application/json' \
    -d "$(python3 -c 'import json,sys;print(json.dumps({"phone":sys.argv[1],"message":sys.argv[2]}))' "$fone" "$1")" || true
}

falhou() {
  echo "$(date -Is) ERRO: $1" >> "$LOG"
  avisar "⚠️ Deploy do site FALHOU ($COMMIT): $1. O site anterior continua no ar. Detalhes: ~/hormone-deploy.log na VM hormone-agent."
  exit 1
}

cd ~/cechella || exit 1
git fetch -q origin main || exit 0
ALVO=$(git rev-parse origin/main)
# Compara com o commit do build no ar (o deploy-ana.sh também puxa a main, então HEAD não basta).
[ "$(cat web/.next/BUILD_COMMIT 2>/dev/null)" = "$ALVO" ] && exit 0
COMMIT=$(git log --oneline -1 origin/main | cut -c1-70)
echo "$(date -Is) deploy $(git rev-parse --short origin/main)" >> "$LOG"
git checkout -q -- web/tsconfig.json 2>/dev/null || true
if [ "$(git rev-parse HEAD)" != "$ALVO" ]; then
  git merge -q --ff-only origin/main >> "$LOG" 2>&1 || falhou "não consegui atualizar o código (alterações locais na VM?)"
fi
cd web
npm ci --no-audit --no-fund >> "$LOG" 2>&1 || falhou "falha ao instalar dependências (npm ci)"
rm -rf .next-novo
if NODE_OPTIONS=--max-old-space-size=3072 NEXT_DIST_DIR=.next-novo npx next build >> "$LOG" 2>&1; then
  echo "$ALVO" > .next-novo/BUILD_COMMIT
  rm -rf .next-antigo && mv .next .next-antigo && mv .next-novo .next
  pm2 restart hormone-web --update-env >> "$LOG" 2>&1
  sleep 8
  if curl -s -o /dev/null -m 20 -w '%{http_code}' http://127.0.0.1:3000/login | grep -q '^200$'; then
    echo "$(date -Is) OK $COMMIT" >> "$LOG"
    avisar "✅ Site publicado: $COMMIT"
  else
    rm -rf .next && mv .next-antigo .next && pm2 restart hormone-web --update-env >> "$LOG" 2>&1
    falhou "o site novo não respondeu depois de publicado; voltei para a versão anterior"
  fi
else
  rm -rf .next-novo
  falhou "build falhou"
fi
