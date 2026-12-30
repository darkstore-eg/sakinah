#!/usr/bin/env bash
# One-shot install of the book-search service on a clean Ubuntu/Debian server.
#
#   sudo DOMAIN=sakinah.duckdns.org bash install.sh   # + Caddy and a real TLS certificate
#   sudo bash install.sh                              # loopback only, no TLS (not reachable from outside)
#   sudo MODE=python bash install.sh                  # force the systemd path, skip docker
#
# Environment:
#   DOMAIN     hostname that already points at this server. When set, Caddy is
#              installed in front of the service and gets a Let's Encrypt cert.
#              When empty, the service listens on 127.0.0.1 only and is NOT
#              reachable from the internet (deliberate: no plain HTTP exposed).
#   MODE       auto (default) | docker | python. auto tries docker and falls
#              back to systemd + python3 if docker cannot be installed or run.
#   ACME_EMAIL optional contact address for Let's Encrypt.
#   REPO_URL, BRANCH, WORKDIR as before.
#
# Every step either succeeds or stops the script with the reason.
set -Eeuo pipefail

REPO_URL="${REPO_URL:-https://github.com/darkstore-eg/sakinah.git}"
BRANCH="${BRANCH:-instinct2/book-search}"
WORKDIR="${WORKDIR:-/opt/sakinah-search}"
DOMAIN="${DOMAIN:-}"
MODE="${MODE:-auto}"
ACME_EMAIL="${ACME_EMAIL:-}"
SERVICE_USER="sakinah"

step() { printf '\n==> %s\n' "$*"; }
die()  { printf '\n!! FAILED: %s\n' "$*" >&2; exit 1; }
warn() { printf '!! %s\n' "$*" >&2; }
trap 'die "unexpected error on line $LINENO (exit $?)"' ERR

[ "$(id -u)" -eq 0 ] || die "run as root (sudo bash install.sh)"
case "$MODE" in auto|docker|python) ;; *) die "MODE must be auto, docker or python (got '$MODE')" ;; esac

step "checking OS"
. /etc/os-release 2>/dev/null || die "cannot read /etc/os-release"
case "${ID:-}" in
  ubuntu|debian) ;;
  *) die "unsupported OS: ${ID:-unknown}. Tested on Ubuntu/Debian only." ;;
esac
echo "    ${PRETTY_NAME:-$ID}"

step "disk space (need ~1.5 GB free for the corpus and the index)"
avail_kb=$(df -Pk / | awk 'NR==2 {print $4}')
[ "$avail_kb" -ge 1500000 ] || die "not enough disk: $((avail_kb/1024)) MB free, need 1500 MB"
echo "    $((avail_kb/1024)) MB free"

step "swap"
if [ "$(awk '/SwapTotal/ {print $2}' /proc/meminfo)" -eq 0 ]; then
  if [ "$avail_kb" -ge 6000000 ]; then
    fallocate -l 2G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=2048 status=none
    chmod 600 /swapfile
    mkswap /swapfile >/dev/null || die "mkswap failed"
    swapon /swapfile || die "swapon failed"
    grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
    echo "    added a 2 GB swapfile"
  else
    warn "no swap and not enough disk to add one; the index build may run out of memory"
  fi
else
  echo "    swap already present"
fi

step "packages: python3, git, curl, ca-certificates"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y || die "apt-get update failed"
apt-get install -y python3 git curl ca-certificates || die "package install failed"
python3 - <<'PY' || die "python3 is older than 3.10"
import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)
PY
echo "    $(python3 -V)   $(git --version)   $(curl --version | head -1)"

step "code"
if [ -d "$WORKDIR/.git" ]; then
  git -C "$WORKDIR" fetch --depth 1 origin "$BRANCH" || die "git fetch failed"
  git -C "$WORKDIR" checkout -f FETCH_HEAD || die "git checkout failed"
else
  mkdir -p "$WORKDIR"
  git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$WORKDIR" || die "git clone failed for $REPO_URL ($BRANCH)"
fi
makefile=$(find "$WORKDIR" -maxdepth 3 -name make_index.sh -print -quit)
[ -n "$makefile" ] || die "make_index.sh not found under $WORKDIR"
SEARCH_DIR=$(dirname "$makefile")
[ -f "$SEARCH_DIR/app.py" ] || die "app.py not found in $SEARCH_DIR"
echo "    service dir: $SEARCH_DIR"
cd "$SEARCH_DIR"

step "index (downloads ~300 MB, builds a ~740 MB index; 5-10 minutes)"
sh make_index.sh || die "index build failed (see the output above)"
[ -s data/index.db ] || die "index file missing after build"
echo "    $(du -h data/index.db | cut -f1) index"

# ---------------------------------------------------------------- start service
docker_ok=0
try_docker() {
  if ! command -v docker >/dev/null 2>&1; then
    curl -fsSL https://get.docker.com -o /tmp/get-docker.sh || return 1
    sh /tmp/get-docker.sh || return 1
  fi
  docker compose version >/dev/null 2>&1 || apt-get install -y docker-compose-plugin >/dev/null 2>&1
  docker compose version >/dev/null 2>&1 || return 1
  systemctl enable --now docker >/dev/null 2>&1 || return 1
  return 0
}

start_python_service() {
  step "systemd service (no docker)"
  id -u "$SERVICE_USER" >/dev/null 2>&1 || useradd --system --home "$SEARCH_DIR" --shell /usr/sbin/nologin "$SERVICE_USER"
  chown -R "$SERVICE_USER":"$SERVICE_USER" "$SEARCH_DIR/data" "$SEARCH_DIR/corpus" 2>/dev/null || true
  cat > /etc/systemd/system/sakinah-search.service <<UNIT
[Unit]
Description=SAKINA book search
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$SERVICE_USER
WorkingDirectory=$SEARCH_DIR
Environment=SAKINA_INDEX=$SEARCH_DIR/data/index.db
Environment=SAKINA_HOST=127.0.0.1
Environment=PORT=8080
Environment=SAKINA_DAILY_CAP=20000
ExecStart=/usr/bin/python3 $SEARCH_DIR/app.py
Restart=always
RestartSec=3
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full
ProtectHome=yes
MemoryMax=3G

[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload || die "systemctl daemon-reload failed"
  systemctl enable --now sakinah-search || die "could not start sakinah-search (journalctl -u sakinah-search)"
  sleep 2
  systemctl is-active --quiet sakinah-search || die "sakinah-search is not running (journalctl -u sakinah-search)"
  echo "    systemd unit sakinah-search is active"
}

start_docker_service() {
  step "docker container"
  docker compose up -d --build || return 1
  docker compose ps
  return 0
}

if [ "$MODE" = "python" ]; then
  start_python_service
else
  step "docker"
  if try_docker; then
    echo "    $(docker --version)"
    if start_docker_service; then
      docker_ok=1
    else
      warn "docker compose failed; falling back to the systemd path"
      docker compose logs --tail 30 || true
      docker compose down || true
    fi
  else
    warn "docker could not be installed on this machine; using the systemd path instead"
  fi
  [ "$docker_ok" = "1" ] || start_python_service
fi

step "health check"
ok=0
for i in $(seq 1 30); do
  if out=$(curl -fsS --max-time 3 http://127.0.0.1:8080/health 2>/dev/null); then
    echo "    $out"
    ok=1
    break
  fi
  sleep 2
done
if [ "$ok" != "1" ]; then
  [ "$docker_ok" = "1" ] && docker compose logs --tail 40
  journalctl -u sakinah-search -n 40 --no-pager 2>/dev/null || true
  die "service did not answer /health within 60s"
fi

# ---------------------------------------------------------------- TLS in front
if [ -n "$DOMAIN" ]; then
  if printf '%s' "$DOMAIN" | grep -Eq '^[0-9]{1,3}(\.[0-9]{1,3}){3}$'; then
    step "TLS for the bare IP $DOMAIN (Let's Encrypt shortlived certificates)"
    bash "$SEARCH_DIR/tls-ip.sh" "$DOMAIN" || die "IP certificate failed; the service stays loopback-only, nothing is exposed"
    printf '\n==> INSTALL OK.\n'
    printf '    public:  https://%s/search?q=الصلاة&limit=5\n' "$DOMAIN"
    printf '    health:  https://%s/health\n' "$DOMAIN"
    exit 0
  fi
  step "caddy + TLS for $DOMAIN"
  if ! command -v caddy >/dev/null 2>&1; then
    apt-get install -y debian-keyring debian-archive-keyring apt-transport-https gnupg || die "cannot install apt helpers for caddy"
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --batch --yes --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg || die "cannot fetch the caddy signing key"
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list || die "cannot fetch the caddy apt source"
    apt-get update -y || die "apt-get update failed"
    apt-get install -y caddy || die "caddy install failed"
  fi
  mkdir -p /var/log/caddy
  if [ -n "$ACME_EMAIL" ]; then
    cat > /etc/caddy/Caddyfile <<CADDY
{
	email $ACME_EMAIL
}
$DOMAIN {
	encode zstd gzip
	reverse_proxy 127.0.0.1:8080
	header {
		Strict-Transport-Security "max-age=31536000"
		X-Content-Type-Options "nosniff"
	}
	log {
		output file /var/log/caddy/access.log
		format console
	}
}
CADDY
  else
    cat > /etc/caddy/Caddyfile <<CADDY
$DOMAIN {
	encode zstd gzip
	reverse_proxy 127.0.0.1:8080
	header {
		Strict-Transport-Security "max-age=31536000"
		X-Content-Type-Options "nosniff"
	}
	log {
		output file /var/log/caddy/access.log
		format console
	}
}
CADDY
  fi
  caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile || die "Caddyfile is invalid"
  systemctl enable --now caddy || die "could not start caddy"
  systemctl reload caddy || systemctl restart caddy || die "could not reload caddy"
  echo "    waiting for the certificate (needs port 80 reachable and $DOMAIN pointing here)"
  tls_ok=0
  for i in $(seq 1 20); do
    if out=$(curl -fsS --max-time 5 "https://$DOMAIN/health" 2>/dev/null); then
      echo "    https://$DOMAIN/health -> $out"
      tls_ok=1
      break
    fi
    sleep 3
  done
  if [ "$tls_ok" != "1" ]; then
    warn "no HTTPS answer yet. Check: DNS for $DOMAIN points at this server, port 80 and 443 are open,"
    warn "then: journalctl -u caddy -n 50 --no-pager"
    die "TLS is not working; the service is still loopback-only, so nothing is exposed"
  fi
  if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
    ufw allow 22/tcp >/dev/null 2>&1 || true
    ufw allow 80/tcp >/dev/null 2>&1 || true
    ufw allow 443/tcp >/dev/null 2>&1 || true
    echo "    ufw: 22/80/443 allowed; 8080 stays closed"
  fi
  printf '\n==> INSTALL OK.\n'
  printf '    public:  https://%s/search?q=الصلاة&limit=5\n' "$DOMAIN"
  printf '    health:  https://%s/health\n' "$DOMAIN"
else
  printf '\n==> INSTALL OK, but the service is NOT public.\n'
  printf '    It listens on 127.0.0.1:8080 only (deliberate: no plain HTTP on the internet).\n'
  printf '    Test it from the server:  curl -s "http://127.0.0.1:8080/search?q=الصلاة"\n'
  printf '    From your laptop:         ssh -N -L 8080:127.0.0.1:8080 root@<server-ip>\n'
  printf '    To make it public, rerun with DOMAIN=<hostname that points here>; Caddy adds TLS.\n'
fi
