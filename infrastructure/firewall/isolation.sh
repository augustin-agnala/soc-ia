#!/usr/bin/env bash
# ============================================================================
# firewall/isolation.sh
#
# Isole le réseau overlay Docker Swarm 10.100.0.0/24 du LAN 10.10.0.0/24.
# L'accès Internet reste autorisé (le trafic sort en NAT via l'interface WAN
# et n'est pas concerné par ces DROP qui ciblent la destination LAN).
#
# Chaînes visées : DOCKER-USER (chaîne dédiée aux règles utilisateur, insérée
# par Docker avant DOCKER-FORWARD ; jamais écrasée par docker).
#
# Persistance : script systemd (soc-ia-isolation.service) qui rejoue les règles
# à chaque boot AVANT docker.service.
#
# Idempotent : detecte les règles avant de les insérer.
# ============================================================================
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERR: run as root (sudo)" >&2
  exit 1
fi

LAN_CIDR="${LAN_CIDR:-10.10.0.0/24}"
OVERLAY_CIDR="${OVERLAY_CIDR:-10.100.0.0/24}"

apt-get install -y -qq iptables >/dev/null 2>&1 || true

apply_rules() {
  local pairs=(
    "-s $OVERLAY_CIDR -d $LAN_CIDR"
    "-s $LAN_CIDR -d $OVERLAY_CIDR"
  )
  # S'assurer que la chaîne DOCKER-USER existe (elle est créée par docker mais
  # peut être absente si docker n'a jamais démarré). On la crée sinon.
  if ! iptables -nL DOCKER-USER >/dev/null 2>&1; then
    iptables -N DOCKER-USER
    iptables -A DOCKER-USER -j RETURN
  fi
  for spec in "${pairs[@]}"; do
    # $spec est volontairement découpé en mots (options iptables).
    # shellcheck disable=SC2086
    if ! iptables -C DOCKER-USER $spec -j DROP 2>/dev/null; then
      echo "  + iptables -I DOCKER-USER $spec -j DROP"
      # shellcheck disable=SC2086
      iptables -I DOCKER-USER $spec -j DROP
    fi
  done
}

echo "==> Applying isolation rules ($OVERLAY_CIDR <X> $LAN_CIDR)"
apply_rules

# systemd unit + script de rejeu
install -d /usr/local/sbin
cat > /usr/local/sbin/soc-ia-isolation.sh <<EOF
#!/usr/bin/env bash
set -euo pipefail
LAN_CIDR="$LAN_CIDR"
OVERLAY_CIDR="$OVERLAY_CIDR"
$(declare -f apply_rules)
apply_rules
EOF
chmod +x /usr/local/sbin/soc-ia-isolation.sh

cat > /etc/systemd/system/soc-ia-isolation.service <<'EOF'
[Unit]
Description=SOC IA network isolation (overlay <-> LAN drop rules)
After=network-online.target
Before=docker.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/soc-ia-isolation.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now soc-ia-isolation.service

echo "==> Current DOCKER-USER rules:"
iptables -nL DOCKER-USER --line-numbers
