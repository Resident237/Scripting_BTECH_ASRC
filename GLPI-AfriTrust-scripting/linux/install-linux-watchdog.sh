#!/usr/bin/env bash
# Installe le watchdog Linux et son timer systemd hebdomadaire (dimanche, 12 h).
set -Eeuo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Exécuter avec sudo : sudo $0"
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WATCHDOG_SOURCE="${SCRIPT_DIR}/watchdog-glpi.sh"
WATCHDOG_DEST="/usr/local/sbin/watchdog-glpi.sh"

if [[ ! -f "$WATCHDOG_SOURCE" ]]; then
  echo "Script watchdog introuvable : $WATCHDOG_SOURCE"
  exit 1
fi

install -m 0750 "$WATCHDOG_SOURCE" "$WATCHDOG_DEST"

cat > /etc/systemd/system/glpi-watchdog.service <<'UNIT'
[Unit]
Description=Surveillance de GLPI Agent

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/watchdog-glpi.sh
UNIT

cat > /etc/systemd/system/glpi-watchdog.timer <<'UNIT'
[Unit]
Description=Exécution hebdomadaire du watchdog GLPI

[Timer]
OnCalendar=Sun *-*-* 12:00:00
Persistent=true
Unit=glpi-watchdog.service

[Install]
WantedBy=timers.target
UNIT

systemctl daemon-reload
systemctl enable --now glpi-watchdog.timer

echo "Watchdog installé."
echo "Prochaine exécution :"
systemctl list-timers glpi-watchdog.timer
echo
echo "Test immédiat : systemctl start glpi-watchdog.service"
