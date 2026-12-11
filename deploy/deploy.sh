#!/usr/bin/env bash
#
# Push the stack files to the server and roll the containers. This is the
# everyday "deploy" — it also upgrades Umami/Postgres when new images exist.
#
# Usage:
#   ./deploy/deploy.sh

set -euo pipefail

cd "$(dirname "$0")/.."
[[ -f config.env ]] && source config.env

: "${EIP:?Run provision/create.sh first (config.env missing EIP)}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/boombox-key.pem}"
SSH_USER="${SSH_USER:-ubuntu}"
SSH=(ssh -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 "$SSH_USER@$EIP")

echo "==> Syncing stack files to $EIP"
scp -q -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new deploy/compose.yaml "$SSH_USER@$EIP:/tmp/compose.yaml"

echo "==> Pulling images and restarting"
"${SSH[@]}" "sudo bash -s" <<'REMOTE'
set -euo pipefail
install -o root -g root -m 644 /tmp/compose.yaml /srv/umami/compose.yaml
cd /srv/umami
docker compose pull
docker compose up -d
docker compose ps
REMOTE

echo "Deploy complete."
