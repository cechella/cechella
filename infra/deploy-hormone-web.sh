#!/bin/bash
# Publica o site na VM agora (o mesmo que o deploy automático faz quando a main muda).
set -euo pipefail
cd ~/cechella
git fetch -q origin main
git checkout -q -- web/tsconfig.json 2>/dev/null || true
git merge -q --ff-only origin/main
cd web
npm ci --no-audit --no-fund
rm -rf .next-novo
NODE_OPTIONS=--max-old-space-size=3072 NEXT_DIST_DIR=.next-novo npx next build
git rev-parse HEAD > .next-novo/BUILD_COMMIT
rm -rf .next-antigo && mv .next .next-antigo && mv .next-novo .next
pm2 restart hormone-web --update-env
echo "✅ hormone-web atualizado: $(git log --oneline -1)"
