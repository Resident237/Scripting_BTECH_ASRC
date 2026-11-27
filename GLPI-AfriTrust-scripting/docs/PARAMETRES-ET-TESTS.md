# Paramètres et scénarios de test

## Correspondance indicative des machines du projet

| Site | Nom de machine | Type | Tag proposé |
|---|---|---|---|
| Siège | `SIEGE-PC01` | Windows | `SIEGE` |
| Agence Douala | `AG-DLA-PC01` | Windows | `AGENCE_DLA` |
| Agence Yaoundé | `AG-YDE-SRV01` | Linux | `AGENCE_YDE` |
| Agence Bafoussam | `AG-BAF-PC01` | Linux | `AGENCE_BAF` |

Les noms et tags sont des exemples conformes au scénario de projet. Adapter les valeurs aux machines effectivement installées.

## Test Windows : déploiement

1. Vérifier que le dépôt HTTP est actif.
2. Depuis le poste d'administration, tester :
   `Test-NetConnection 192.168.147.1 -Port 8080`
3. Vérifier WinRM :
   `Test-NetConnection IP_DU_POSTE -Port 5985`
4. Lancer `Deploy-GLPI-Remote.ps1`.
5. Saisir IP, nom, puis tag.
6. Contrôler le service :
   `Get-Service glpi-agent`
7. Vérifier la présence de l'ordinateur dans GLPI.

## Test Windows : watchdog

1. Installer le watchdog avec `Install-Windows-Watchdog.ps1`.
2. Arrêter le service :
   `Stop-Service glpi-agent`
3. Lancer manuellement le script watchdog en administrateur :
   `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\GLPI\Watchdog-GLPI-Agent.ps1"`
4. Vérifier :
   `Get-Service glpi-agent`
5. Consulter :
   `Get-Content C:\ProgramData\GLPI\watchdog.log`

## Test Linux : déploiement

1. Vérifier le nom :
   `hostname`
2. Vérifier l'accès au serveur :
   `curl -I http://ADRESSE_SERVEUR_GLPI/`
3. Lancer :
   `sudo ./deploy-glpi-agent.sh`
4. Vérifier :
   `systemctl status glpi-agent`
5. Lire :
   `sudo tail -n 50 /var/log/glpi_deploy.log`

## Test Linux : watchdog

1. Installer :
   `sudo ./install-linux-watchdog.sh`
2. Vérifier le timer :
   `systemctl list-timers glpi-watchdog.timer`
3. Arrêter le service :
   `sudo systemctl stop glpi-agent`
4. Exécuter le watchdog :
   `sudo systemctl start glpi-watchdog.service`
5. Vérifier :
   `systemctl is-active glpi-agent`
6. Lire :
   `sudo tail -n 50 /var/log/glpi-watchdog.log`

## À savoir

Le watchdog Linux fourni déclenche une commande d'inventaire à chaque exécution hebdomadaire. Le watchdog Windows vérifie et relance le service ; l'inventaire est ensuite réalisé par le fonctionnement normal de l'agent et sa planification propre.
