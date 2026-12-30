#!/usr/bin/env bash
# TLS for a bare IP address, no domain needed.
#
#   sudo bash tls-ip.sh 203.0.113.10
#
# Let's Encrypt started issuing certificates for IP addresses on 2026-01-15.
# They only come in the "shortlived" profile (160 hours) and can only be
# validated over HTTP-01 or TLS-ALPN-01, so port 80 must answer the CA at every
# renewal. Certbot's apt version is too old for this; acme.sh 3.1.2+ does it.
#
# Expects Caddy to be installed and to proxy 127.0.0.1:8080 (install.sh does
# that). Caddy serves the ACME challenge files, then loads the issued cert.
#
# NOT YET RUN AGAINST A PUBLIC IP: written and syntax-checked, untested end to
# end. First run on the real server should be watched.
set -Eeuo pipefail

IP="${1:-}"
[ -n "$IP" ] || { echo "usage: sudo bash tls-ip.sh <public-ipv4>" >&2; exit 1; }
echo "$IP" | grep -Eq '^[0-9]{1,3}(\.[0-9]{1,3}){3}$' || { echo "not an IPv4 address: $IP" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }

ACME_DIR=/root/.acme.sh
WEBROOT=/var/www/acme
CADDYFILE=/etc/caddy/Caddyfile
step() { printf '\n==> %s\n' "$*"; }
die()  { printf '\n!! FAILED: %s\n' "$*" >&2; exit 1; }

step "acme.sh"
if [ ! -x "$ACME_DIR/acme.sh" ]; then
  curl -fsSL https://get.acme.sh | sh -s email="admin@$IP" || die "acme.sh install failed"
fi
"$ACME_DIR/acme.sh" --version

step "caddy serves the challenge directory"
mkdir -p "$WEBROOT/.well-known/acme-challenge"
cat > "$CADDYFILE" <<CADDY
$IP {
	encode zstd gzip
	@acme path /.well-known/acme-challenge/*
	handle @acme {
		root * $WEBROOT
		file_server
	}
	handle {
		reverse_proxy 127.0.0.1:8080
	}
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
mkdir -p /var/log/caddy
caddy validate --config "$CADDYFILE" --adapter caddyfile || die "Caddyfile is invalid"
systemctl enable --now caddy || die "could not start caddy"
systemctl reload caddy || systemctl restart caddy || die "could not reload caddy"

step "certificate for $IP (shortlived profile, valid 160 hours)"
"$ACME_DIR/acme.sh" --issue --server letsencrypt --cert-profile shortlived \
  -d "$IP" -w "$WEBROOT" --keylength ec-256 \
  || die "acme.sh could not issue a certificate for $IP (is port 80 reachable from the internet?)"

step "install the certificate where Caddy reads it"
install -d /etc/caddy/certs
"$ACME_DIR/acme.sh" --install-cert -d "$IP" --ecc \
  --key-file /etc/caddy/certs/ip.key \
  --fullchain-file /etc/caddy/certs/ip.crt \
  --reloadcmd "systemctl reload caddy" \
  || die "could not install the certificate"

step "point Caddy at the certificate"
python3 - "$CADDYFILE" "$IP" <<'PY'
import sys
path, ip = sys.argv[1], sys.argv[2]
text = open(path, encoding="utf-8").read()
if "tls /etc/caddy/certs/ip.crt" not in text:
    text = text.replace(ip + " {", ip + " {\n\ttls /etc/caddy/certs/ip.crt /etc/caddy/certs/ip.key", 1)
    open(path, "w", encoding="utf-8").write(text)
    print("added the tls line")
else:
    print("tls line already present")
PY
caddy validate --config "$CADDYFILE" --adapter caddyfile || die "Caddyfile is invalid after adding the certificate"
systemctl reload caddy || die "could not reload caddy"

step "check it from this machine"
ok=0
for i in $(seq 1 10); do
  if out=$(curl -fsS --max-time 5 "https://$IP/health" 2>/dev/null); then
    echo "    https://$IP/health -> $out"
    ok=1
    break
  fi
  sleep 2
done
[ "$ok" = "1" ] || die "HTTPS to $IP is not answering yet: journalctl -u caddy -n 50"

printf '\n==> TLS OK on https://%s\n' "$IP"
printf '    Renewal: acme.sh installs a cron job that renews at ~half of the 160-hour life\n'
printf '    and reloads Caddy. Check it with: %s/acme.sh --list\n' "$ACME_DIR"
printf '    Port 80 must stay open: the CA validates over HTTP every renewal.\n'
