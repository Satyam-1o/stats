#!/usr/bin/env bash
#
# One-time setup of the analytics server. Run after provision/create.sh has
# created the box and (ideally) after the DNS A record points at its Elastic IP.
#
# Installs Docker + Caddy, adds a 2 GB swap file (so a 1 GB box stays happy),
# generates the app secrets, and brings the Umami + Postgres stack up.
#
# Usage:
#   ./deploy/bootstrap.sh

set -euo pipefail

cd "$(dirname "$0")/.."
[[ -f config.env ]] && source config.env

: "${EIP:?Run provision/create.sh first (config.env missing EIP)}"
DOMAIN="${DOMAIN:-stats.satyyam.me}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/boombox-key.pem}"
SSH_USER="${SSH_USER:-ubuntu}"
SSH=(ssh -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 "$SSH_USER@$EIP")

echo "==> Targeting $SSH_USER@$EIP ($DOMAIN)"

echo "==> Installing packages and swap"
"${SSH[@]}" "sudo bash -s" <<'REMOTE'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y install ca-certificates curl caddy docker.io docker-compose-v2

# 2 GB swap so the 1 GB instance has headroom for Postgres + Umami.
if ! swapon --show | grep -q '/swapfile'; then
	fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
	chmod 600 /swapfile
	mkswap /swapfile
	swapon /swapfile
	grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
	echo 'vm.swappiness=10' > /etc/sysctl.d/99-analytics-swap.conf
	sysctl -p /etc/sysctl.d/99-analytics-swap.conf >/dev/null
fi

systemctl enable --now docker
mkdir -p /srv/umami /var/backups/umami
REMOTE

echo "==> Copying stack files"
scp -q -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new \
	deploy/compose.yaml deploy/Caddyfile "$SSH_USER@$EIP:/tmp/"

echo "==> Writing config, Caddy, and backups"
"${SSH[@]}" "DOMAIN='$DOMAIN' sudo -E bash -s" <<'REMOTE'
set -euo pipefail
install -o root -g root -m 644 /tmp/compose.yaml /srv/umami/compose.yaml

# Caddy: rewrite the domain in the templated config.
sed "s|stats.satyyam.me|${DOMAIN}|g" /tmp/Caddyfile > /etc/caddy/Caddyfile
systemctl reload caddy 2>/dev/null || systemctl restart caddy

# .env: generate secrets once, then leave them alone.
if [[ ! -f /srv/umami/.env ]]; then
	{
		echo "POSTGRES_PASSWORD=$(openssl rand -hex 24)"
		echo "APP_SECRET=$(openssl rand -hex 32)"
	} > /srv/umami/.env
	chmod 600 /srv/umami/.env
	echo "generated /srv/umami/.env"
else
	echo "kept existing /srv/umami/.env"
fi
REMOTE

echo "==> Installing the backup script + cron"
cat backups/backup.sh | "${SSH[@]}" "sudo tee /usr/local/bin/umami-backup.sh >/dev/null && sudo chmod 755 /usr/local/bin/umami-backup.sh"
"${SSH[@]}" "echo '17 3 * * * root /usr/local/bin/umami-backup.sh >> /var/log/umami-backup.log 2>&1' | sudo tee /etc/cron.d/umami-backup >/dev/null"

echo "==> Starting the stack"
"${SSH[@]}" "sudo bash -s" <<'REMOTE'
set -euo pipefail
cd /srv/umami
docker compose up -d
sleep 5
docker compose ps
REMOTE

echo
echo "Umami stack is up on $EIP."
echo "Once DNS for $DOMAIN points here, open https://$DOMAIN/ and log in (admin / umami)."
