# Hospedagem fora da Vercel

Desde 27/11/2026 o site `hormoneecosystem.com` (pasta `web/`, Next.js 14) roda na VM **hormone-agent** (GCP `pelagic-hope-342518`, zona `us-central1-f`, IP `35.255.229.131`, e2-standard-2 / 8 GB). Motivo: a Vercel (plano Hobby) bloqueou o projeto em 17/11 por `FAIR_USE_LIMITS_EXCEEDED` (Fast Origin Transfer).

## Na VM

| Item | Onde |
|---|---|
| Site | PM2 `hormone-web` → `next start -p 3000` (limite 1,5 GB, reinicia sozinho) |
| Variáveis | `~/cechella/web/.env.production` (não versionado; permissão 600) |
| Proxy | nginx `/etc/nginx/sites-available/hormone-web` (`hormoneecosystem.com`, `www`) → `127.0.0.1:3000` |
| Agendamentos | crontab do `vcechella` → `~/hormone-cron.sh` (VERVE a cada minuto; relatório da Ana segunda 08:00 BRT). `CRON_SECRET` em `~/.hormone-cron.env`. Log em `~/hormone-cron.log` |
| Deploy | **Automático**: cron a cada 2 min roda `infra/auto-deploy-hormone-web.sh` (se a `main` mudou, compila em `.next-novo` e só troca se o build passar; log em `~/hormone-deploy.log`). Manual: `bash ~/cechella/infra/deploy-hormone-web.sh` |
| Arquivos (imagens do VERVE) | `~/hormone-arquivos`, servidos pelo nginx em `/arquivos/` (`web/lib/storage.ts`, substitui o Vercel Blob) |
| Ana (voz/WhatsApp) | PM2 `ana-master` (porta 3001), inalterado |

## Memória

O navegador do ATLAS (`surf.service`, Chromium) que roda nesta VM causou travamento por falta de memória em 27/11. Ele tem um teto em `/etc/systemd/system/surf.service.d/limite-memoria.conf` (MemoryHigh 1 GB, MemoryMax 1,5 GB, OOMScoreAdjust 800, reinício automático): se passar, só ele é encerrado.

## Avisos e inicialização

- O deploy automático manda no WhatsApp (pelo número da Ana) ✅ quando publica e ⚠️ quando falha; se o site novo não responder após publicar, volta sozinho para a versão anterior. Número em `DEPLOY_AVISO_TELEFONE` no `~/.hormone-cron.env`.
- `~/start-ana.sh` (no boot) faz `pm2 resurrect` e depois `pm2 restart ana-master --update-env`: o resurrect sozinho restaura variáveis antigas do dump do PM2 (em 27/11 isso fez a Ana voltar com o token da Meta vencido e parar de enviar no WhatsApp).

## DNS

Desde 01/12/2026 o DNS está no **Google Cloud DNS** (zona `hormoneecosystem` no projeto `pelagic-hope-342518`). O domínio continua registrado na **GoDaddy**, com os nameservers `ns-cloud-a1..a4.googledomains.com`. A Vercel não participa mais de nada.

Registros: `@` A e `www` CNAME → VM `35.255.229.131`; `ana-master`, `n8n` → `35.255.229.131`; `atlas-api`, `atlas-voice`, `atlas-whatsapp` → `34.63.56.206`; MailerSend (`email`, `mta`, `mlsend2._domainkey`, MX `inbound`, SPF), `_dmarc`, verificação OpenAI (`openai-business-profile.atlasone`) e CAA (`letsencrypt.org`, `pki.goog`, `sectigo.com`).

Editar: `gcloud dns record-sets list --zone=hormoneecosystem` / `record-sets update|create`.

HTTPS do site: Let's Encrypt via certbot na VM (`hormoneecosystem.com` e `www`), renovação automática.

## Variáveis que faltam

A Vercel não devolve variáveis sensíveis. Ainda precisam ser colocadas em `web/.env.production`: `INSTAGRAM_ACCESS_TOKEN` (VERVE), `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET_NAME` (vídeos), `MAILERSEND_API_KEY`, `RESEND_API_KEY` (e-mail), `ATLAS_WEBHOOK_SECRET`, `MERCADOPAGO_TOKEN`/`MP_ACCESS_TOKEN` (hoje o código usa um token embutido). Depois de editar: `pm2 restart hormone-web --update-env` (para `NEXT_PUBLIC_*`, refazer o build).
