# Watchdog local : vérifie et relance le service GLPI Agent.
$ErrorActionPreference = "Continue"
$Root = "C:\ProgramData\GLPI"
$Log = Join-Path $Root "watchdog.log"
New-Item -ItemType Directory -Path $Root -Force | Out-Null

function Log([string]$Message) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $Message" |
        Out-File -FilePath $Log -Append -Encoding utf8
}

Log "========== Début watchdog =========="
$Service = Get-Service -Name "glpi-agent" -ErrorAction SilentlyContinue

if (-not $Service) {
    Log "ERREUR : service glpi-agent introuvable."
    exit 1
}

Set-Service -Name "glpi-agent" -StartupType Automatic

if ($Service.Status -ne "Running") {
    Log "Service arrêté : tentative de redémarrage."
    Start-Service -Name "glpi-agent"
    Start-Sleep -Seconds 5
}

$Service = Get-Service -Name "glpi-agent"
if ($Service.Status -eq "Running") {
    Log "Service GLPI Agent actif."
} else {
    Log "ERREUR : impossible de démarrer le service."
    exit 1
}

Log "Fin watchdog."
