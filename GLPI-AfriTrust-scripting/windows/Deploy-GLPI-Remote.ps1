#requires -Version 5.1
<#
Déploiement distant GLPI Agent sur un ou plusieurs postes Windows.
Le script demande IP, nom attendu et tag pour chaque poste.
Aucun mot de passe n'est stocké dans le script.
#>

$ErrorActionPreference = "Stop"

# Paramètres du laboratoire : à adapter si nécessaire.
$MsiUrl = "http://192.168.147.1:8080/Installateurs/GLPI-Agent-1.21-x64.msi"
$GlpiServer = "http://192.168.147.149/"
$ExpectedSha256 = "152BD777ABC5A6D0E8A1F163AF25C6B8C166F47895D115076B480863A5F0DE6C"

function Write-Info([string]$Message) {
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}
function Write-Fail([string]$Message) {
    Write-Host "[ERREUR] $Message" -ForegroundColor Red
}

Write-Host "`n=== Déploiement distant GLPI Agent ===" -ForegroundColor Green
Write-Host "Serveur GLPI : $GlpiServer"
Write-Host "MSI : $MsiUrl`n"

do {
    $TargetIp = Read-Host "Adresse IP du poste Windows (vide pour terminer)"
    if ([string]::IsNullOrWhiteSpace($TargetIp)) { break }

    $ExpectedName = (Read-Host "Nom attendu du poste").Trim()
    if ([string]::IsNullOrWhiteSpace($ExpectedName)) {
        Write-Fail "Le nom du poste est obligatoire."
        continue
    }

    # Le tag n'est demandé qu'après l'IP et le nom.
    $Tag = (Read-Host "Tag GLPI à attribuer (ex. SIEGE, AGENCE_DLA)").Trim()
    if ([string]::IsNullOrWhiteSpace($Tag)) {
        Write-Fail "Le tag est obligatoire."
        continue
    }

    try {
        $Credential = Get-Credential -Message "Identifiants administrateur pour $ExpectedName ($TargetIp)"
        if (-not $Credential) { throw "Identifiants non fournis." }

        Write-Info "Test WinRM vers $TargetIp..."
        Test-WSMan -ComputerName $TargetIp -ErrorAction Stop | Out-Null

        $RemoteName = Invoke-Command -ComputerName $TargetIp -Credential $Credential -ScriptBlock {
            $env:COMPUTERNAME
        } -ErrorAction Stop

        if ($RemoteName -ine $ExpectedName) {
            throw "Nom réel '$RemoteName' différent du nom attendu '$ExpectedName'. Déploiement annulé."
        }

        Write-Info "Nom validé : $RemoteName. Déploiement..."
        $Result = Invoke-Command -ComputerName $TargetIp -Credential $Credential -ArgumentList $MsiUrl,$GlpiServer,$Tag,$ExpectedSha256 -ScriptBlock {
            param($MsiUrl,$GlpiServer,$Tag,$ExpectedSha256)
            $ErrorActionPreference = "Stop"

            $Root = "C:\ProgramData\GLPI"
            New-Item -ItemType Directory -Path $Root -Force | Out-Null
            $Log = Join-Path $Root "deployment.log"
            function Log([string]$Text) {
                "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $Text" |
                    Tee-Object -FilePath $Log -Append
            }

            $MsiPath = Join-Path $env:TEMP "GLPI-Agent-1.21-x64.msi"
            Log "Téléchargement du MSI : $MsiUrl"
            Invoke-WebRequest -Uri $MsiUrl -OutFile $MsiPath -UseBasicParsing

            $ActualHash = (Get-FileHash -Path $MsiPath -Algorithm SHA256).Hash
            if ($ExpectedSha256 -and $ActualHash -ne $ExpectedSha256) {
                throw "SHA256 invalide. Attendu=$ExpectedSha256 ; obtenu=$ActualHash"
            }
            Log "Contrôle SHA256 réussi."

            Log "Installation GLPI Agent. Serveur=$GlpiServer ; Tag=$Tag"
            $Arguments = "/i `"$MsiPath`" /qn SERVER=`"$GlpiServer`" TAG=`"$Tag`" RUNNOW=1"
            $Process = Start-Process -FilePath "msiexec.exe" -ArgumentList $Arguments -Wait -PassThru
            if ($Process.ExitCode -notin @(0,3010)) {
                throw "Installation MSI échouée. Code=$($Process.ExitCode)"
            }

            $Service = Get-Service -Name "glpi-agent" -ErrorAction Stop
            Set-Service -Name "glpi-agent" -StartupType Automatic
            if ($Service.Status -ne "Running") { Start-Service -Name "glpi-agent" }
            Start-Sleep -Seconds 3
            $Service = Get-Service -Name "glpi-agent"
            if ($Service.Status -ne "Running") { throw "Le service GLPI Agent n'est pas actif." }

            Log "Service GLPI Agent actif."
            Log "Déploiement terminé."
            [pscustomobject]@{
                ComputerName = $env:COMPUTERNAME
                Tag = $Tag
                Service = $Service.Status
                InstallerExitCode = $Process.ExitCode
                Log = $Log
            }
        } -ErrorAction Stop

        Write-Host ($Result | Format-List | Out-String) -ForegroundColor Green
    }
    catch {
        Write-Fail "$ExpectedName ($TargetIp) : $($_.Exception.Message)"
    }

    $Again = Read-Host "Déployer sur un autre poste ? (O/N)"
} while ($Again -match '^(O|OUI|Y|YES)$')

Write-Host "`nFin du déploiement." -ForegroundColor Green
