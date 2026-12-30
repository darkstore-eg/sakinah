#!/usr/bin/env bash
# Point a DuckDNS subdomain at this server and keep the A record fresh.
#
#   sudo DUCKDNS_DOMAIN=sakinah DUCKDNS_TOKEN=<token> bash duckdns.sh
#
# DUCKDNS_DOMAIN is the subdomain only (sakinah, not sakinah.duckdns.org).
# DUCKDNS_TOKEN is the token shown at the top of duckdns.org after sign-in.
#
# The account itself cannot be created by a script: duckdns.org only offers
# sign-in through GitHub, Google or Twitter. Create the subdomain there once,
# copy the token, then run this.
#
# After this runs, install.sh picks it up with:
#   sudo DOMAIN=sakinah.duckdns.org bash install.sh
set -Eeuo pipefail
: "${DUCKDNS_DOMAIN:?set DUCKDNS_DOMAIN, the subdomain only (e.g. sakinah)}"
: "${DUCKDNS_TOKEN:?set DUCKDNS_TOKEN from duckdns.org}"
FQDN="$DUCKDNS_DOMAIN.duckdns.org"
[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo ...)" >&2; exit 1; }

cat > /usr/local/bin/duckdns-update <<SCRIPT
#!/bin/sh
# Refresh the DuckDNS A record for $FQDN with this machine's public address.
ip=\$(curl -fsS --max-time 10 https://api.ipify.org 2>/dev/null || curl -fsS --max-time 10 https://ifconfig.me 2>/dev/null)
[ -n "\$ip" ] || { echo "could not read the public IP" >&2; exit 1; }
resp=\$(curl -fsS --max-time 15 "https://www.duckdns.org/update?domains=$DUCKDNS_DOMAIN&token=$DUCKDNS_TOKEN&ip=\$ip")
[ "\$resp" = "OK" ] || { echo "duckdns answered '\$resp' for ip \$ip" >&2; exit 1; }
echo "\$FQDN -> \$ip"
SCRIPT
chmod 700 /usr/local/bin/duckdns-update

cat > /etc/systemd/system/duckdns-update.service <<'UNIT'
[Unit]
Description=Refresh the DuckDNS record
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/duckdns-update
UNIT

cat > /etc/systemd/system/duckdns-update.timer <<'UNIT'
[Unit]
Description=Refresh the DuckDNS record every 5 minutes

[Timer]
OnBootSec=30s
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
UNIT

systemctl daemon-reload
systemctl enable --now duckdns-update.timer
/usr/local/bin/duckdns-update
echo
echo "DNS now points $FQDN at this server. Next:"
echo "  sudo DOMAIN=$FQDN bash install.sh"
