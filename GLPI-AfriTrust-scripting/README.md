# AfriTrust Bank — Automatisation du déploiement GLPI Agent

Ce dépôt regroupe les scripts de déploiement et de surveillance de GLPI Agent sur un parc multi-sites Windows et Linux.

## 1. Arborescence

```text
GLPI-AfriTrust-Automatisation/
├── README.md
├── windows/
│   ├── Deploy-GLPI-Remote.ps1
│   ├── Install-Windows-Watchdog.ps1
│   └── Watchdog-GLPI-Agent.ps1
├── linux/
│   ├── deploy-glpi-agent.sh
│   ├── watchdog-glpi.sh
│   └── install-linux-watchdog.sh
└── docs/
    └── PARAMETRES-ET-TESTS.md
```

## 2. Principe général

Le déploiement demande les informations nécessaires au lancement :
- adresse IP du poste ;
- nom attendu de la machine ;
- tag GLPI correspondant au site ;
- identifiants administrateur pour les postes Windows distants.

Le script Windows utilise une boucle : il est possible de traiter plusieurs postes à la suite. Le tag est demandé séparément pour chaque poste, après la saisie de son IP et de son nom. Le script vérifie le nom réellement retourné par la machine avant de poursuivre.

Pour Linux, le script est exécuté localement sur chaque machine avec `sudo` ou depuis une session root. Il demande également le nom attendu, le tag et l'adresse du serveur GLPI.

## 3. Pré-requis

### Serveur GLPI
- GLPI accessible depuis les machines clientes.
- Exemple utilisé dans le laboratoire : `http://192.168.147.149/`.
- Vérifier que l'URL correspond à l'instance GLPI réellement utilisée.

### Dépôt Windows
Le script Windows télécharge le MSI depuis un dépôt HTTP accessible par les postes.
Dans le laboratoire, le dépôt était hébergé sur le poste d'administration `192.168.147.1`, port `8080`, avec le fichier :

`Installateurs/GLPI-Agent-1.21-x64.msi`

Pour démarrer le serveur HTTP depuis le dossier contenant `Installateurs` :

```powershell
py -m http.server 8080 --bind 0.0.0.0
```

Adapter l'URL du MSI dans le script si l'adresse du poste d'administration ou le port change.

### Windows
- Windows 10/11 ;
- PowerShell en administrateur ;
- WinRM activé et autorisé sur les postes distants ;
- compte administrateur local ou de domaine ;
- port TCP 5985 accessible (WinRM HTTP) ;
- MSI GLPI Agent x64 disponible sur le dépôt HTTP.

### Linux
- Ubuntu/Debian ;
- droits root ou `sudo` ;
- accès réseau au serveur GLPI et à Internet pour télécharger l'installateur ;
- `systemd` ;
- `curl`, `wget`, `perl` installés par le script si nécessaire.

## 4. Déploiement Windows

Ouvrir PowerShell en administrateur, se placer dans le dossier `windows`, puis exécuter :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\Deploy-GLPI-Remote.ps1
```

Pour chaque poste, saisir :
1. son adresse IP ;
2. son nom attendu (ex. `SIEGE-PC01`) ;
3. son tag GLPI (ex. `SIEGE`, `AGENCE_DLA`) ;
4. les identifiants demandés.

Le script valide la connectivité WinRM, vérifie le nom de la machine, télécharge le MSI, contrôle son SHA-256, installe l'agent, active le service et déclenche un inventaire.

**Sécurité :** le script ne contient aucun mot de passe. Les identifiants sont demandés à l'exécution avec `Get-Credential`. Ne pas enregistrer de mot de passe dans le dépôt Git.

## 5. Déploiement Linux

Copier le dossier `linux` sur la machine cible, puis :

```bash
sudo chmod +x deploy-glpi-agent.sh install-linux-watchdog.sh watchdog-glpi.sh
sudo ./deploy-glpi-agent.sh
```

Le script demande le nom attendu, le tag et l'URL du serveur GLPI. Il contrôle le nom de la machine, installe les dépendances, télécharge l'installateur GLPI Agent, configure l'agent, active le service et déclenche un inventaire.

## 6. Watchdog

### Windows
Depuis PowerShell administrateur :

```powershell
.\Install-Windows-Watchdog.ps1
```

Le script installe le watchdog sur le poste local ou sur plusieurs postes distants. Il crée une tâche planifiée exécutée chaque dimanche à 12 h. Le watchdog vérifie le service GLPI Agent et le redémarre s'il est arrêté.

### Linux
Sur chaque poste Linux :

```bash
sudo ./install-linux-watchdog.sh
```

Le script installe un service et un timer systemd. L'exécution est programmée chaque dimanche à 12 h, selon le fuseau horaire local de la machine. Pour tester immédiatement :

```bash
sudo systemctl start glpi-watchdog.service
sudo systemctl status glpi-watchdog.service
sudo tail -n 50 /var/log/glpi-watchdog.log
```

## 7. Tests de validation

### Windows
```powershell
Test-NetConnection ADRESSE_IP -Port 5985
Get-Service glpi-agent
Get-ScheduledTask -TaskName "GLPI-Agent-Watchdog"
```

### Linux
```bash
hostname
systemctl is-active glpi-agent
systemctl list-timers glpi-watchdog.timer
sudo tail -n 50 /var/log/glpi-watchdog.log
```

### Dans GLPI
Dans **Parc > Ordinateurs**, vérifier :
- le nom de l'équipement ;
- son adresse IP ;
- le système d'exploitation ;
- la date du dernier inventaire ;
- le tag associé.

Le tag doit ensuite être associé à la bonne entité par les règles d'entités GLPI (par exemple `AGENCE_DLA` vers « Agence Douala »). Le tag seul ne garantit pas l'affectation automatique à une entité tant que la règle n'est pas créée et activée.

## 8. Journalisation

- Windows : `C:\ProgramData\GLPI\deployment.log` et `C:\ProgramData\GLPI\watchdog.log`
- Linux : `/var/log/glpi_deploy.log` et `/var/log/glpi-watchdog.log`

## 9. Dépannage rapide

- **WinRM / Accès refusé :** vérifier le compte utilisé, les droits administrateur, WinRM et le port 5985.
- **Nom incorrect :** comparer `hostname` (Linux) ou `hostname` / `$env:COMPUTERNAME` (Windows) avec le nom saisi.
- **MSI inaccessible :** vérifier que le serveur HTTP tourne et que le poste cible peut atteindre l'URL.
- **GLPI inaccessible :** tester l'URL depuis la machine cliente.
- **Inventaire absent :** consulter les journaux, vérifier le tag et l'URL serveur configurés.

## 10. Publication GitHub

Avant de publier :
1. vérifier et adapter les adresses IP, URL et chemins de dépôt ;
2. ne jamais ajouter de mot de passe, clé privée, fichier de configuration sensible ou export GLPI ;
3. vérifier que les journaux ne contiennent pas d'informations confidentielles ;
4. créer un dépôt GitHub vide ;
5. depuis la racine du dossier :

```bash
git init
git add .
git commit -m "Ajout des scripts de déploiement et watchdog GLPI"
git branch -M main
git remote add origin https://github.com/UTILISATEUR/NOM-DU-DEPOT.git
git push -u origin main
```

Remplacer l'URL distante par celle du dépôt GitHub créé.
