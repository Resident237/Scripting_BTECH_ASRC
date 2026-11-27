#!/usr/bin/env bash
# Vérifie GLPI Agent, réactive le démarrage automatique et relance le service si nécessaire.
set -u
LOG="/var/log/glpi-watchdog.log"
SERVICE="glpi-agent"

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') - $*" | tee -a "$LOG"
}

if [[ "${EUID}" -ne 0 ]]; then
  echo "Ce script doit être exécuté en root."
  exit 1
fi

log "========== DEBUT WATCHDOG GLPI =========="

if ! command -v glpi-agent >/dev/null 2>&1; then
  log "ERREUR : GLPI Agent introuvable."
  exit 1
fi

systemctl enable "$SERVICE" >> "$LOG" 2>&1
if ! systemctl is-active --quiet "$SERVICE"; then
  log "Service arrêté : tentative de redémarrage."
  systemctl restart "$SERVICE" >> "$LOG" 2>&1
  sleep 5
fi

if systemctl is-active --quiet "$SERVICE"; then
  log "Service GLPI Agent actif."
else
  log "ERREUR : impossible de démarrer GLPI Agent."
  exit 1
fi

log "Déclenchement de l'inventaire..."
if glpi-agent --force >> "$LOG" 2>&1; then
  log "Commande d'inventaire exécutée."
else
  log "ERREUR : échec de la commande d'inventaire."
  exit 1
fi

log "RESULTAT : WATCHDOG TERMINE"
log "======================================"
