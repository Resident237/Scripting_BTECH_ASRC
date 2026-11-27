#!/usr/bin/env bash
# Déploiement interactif de GLPI Agent sur Ubuntu/Debian.
set -Eeuo pipefail

LOG="/var/log/glpi_deploy.log"
VERSION="1.21"
INSTALLER="/tmp/glpi-agent-${VERSION}-linux-installer.pl"

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') - $*" | tee -a "$LOG"
}
fail() {
  log "ERREUR : $*"
  exit 1
}
ask() {
  local prompt="$1" value
  read -r -p "$prompt" value
  printf '%s' "$value"
}

if [[ "${EUID}" -ne 0 ]]; then
  echo "Exécuter avec sudo : sudo $0"
  exit 1
fi

echo "=== Déploiement GLPI Agent Linux ==="
EXPECTED_HOST="$(ask 'Nom attendu de la machine (ex. AG-YDE-SRV01) : ')"
TAG="$(ask 'Tag GLPI (ex. AGENCE_YDE) : ')"
GLPI_SERVER="$(ask 'URL du serveur GLPI [http://192.168.147.149/] : ')"
GLPI_SERVER="${GLPI_SERVER:-http://192.168.147.149/}"

[[ -n "$EXPECTED_HOST" ]] || fail "Nom de machine obligatoire."
[[ -n "$TAG" ]] || fail "Tag obligatoire."

mkdir -p /var/log
touch "$LOG"
log "========== DEBUT DEPLOIEMENT =========="

ACTUAL_HOST="$(hostname)"
if [[ "${ACTUAL_HOST,,}" != "${EXPECTED_HOST,,}" ]]; then
  fail "Nom incorrect : détecté '$ACTUAL_HOST', attendu '$EXPECTED_HOST'. Renommer la machine avant le déploiement."
fi
log "Machine validée : $ACTUAL_HOST"

if [[ ! -f /etc/os-release ]] || ! grep -Eqi 'ubuntu|debian' /etc/os-release; then
  fail "Distribution non prise en charge : Ubuntu/Debian requis."
fi

log "Installation des dépendances..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y >> "$LOG" 2>&1
apt-get install -y curl wget perl dmidecode pciutils usbutils net-tools ca-certificates >> "$LOG" 2>&1

log "Test du serveur GLPI : $GLPI_SERVER"
HTTP_CODE="$(curl -L -s -o /dev/null -w '%{http_code}' --connect-timeout 10 "$GLPI_SERVER" || true)"
[[ "$HTTP_CODE" =~ ^(200|301|302)$ ]] || fail "Serveur GLPI inaccessible (HTTP $HTTP_CODE)."

URL="https://github.com/glpi-project/glpi-agent/releases/download/${VERSION}/glpi-agent-${VERSION}-linux-installer.pl"
log "Téléchargement de GLPI Agent $VERSION..."
wget -q -O "$INSTALLER" "$URL" || fail "Téléchargement impossible : $URL"
[[ -s "$INSTALLER" ]] || fail "Installateur vide."

log "Installation avec tag $TAG..."
perl "$INSTALLER" --server="$GLPI_SERVER" --tag="$TAG" --runnow >> "$LOG" 2>&1 || fail "Installation GLPI Agent échouée."

systemctl enable glpi-agent >> "$LOG" 2>&1
systemctl restart glpi-agent
sleep 4
systemctl is-active --quiet glpi-agent || fail "Service GLPI Agent inactif."

log "Inventaire forcé..."
glpi-agent --force >> "$LOG" 2>&1 || fail "La commande d'inventaire a échoué."

log "Déploiement réussi."
log "Machine : $ACTUAL_HOST | IP : $(hostname -I) | Tag : $TAG"
log "Serveur : $GLPI_SERVER | Version : $(glpi-agent --version 2>&1 | head -n 1)"
