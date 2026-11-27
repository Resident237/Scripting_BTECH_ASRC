#requires -Version 5.1
<#
Installe le watchdog Windows et une tâche planifiée chaque dimanche à 12 h.
Mode local par défaut. Possibilité de choisir plusieurs postes distants.
#>
$ErrorActionPreference = "Stop"
$LocalScript = Join-Path $PSScriptRoot "Watchdog-GLPI-Agent.ps1"
if (-not (Test-Path $LocalScript)) { throw "Script absent : $LocalScript" }

$Mode = Read-Host "Installation sur ce poste (L) ou sur des postes distants (D) ?"
$Targets = @()

if ($Mode -match '^(D|DISTANT)$') {
    do {
        $Ip = Read-Host "IP du poste distant (vide pour terminer)"
        if ([string]::IsNullOrWhiteSpace($Ip)) { break }
        $Name = Read-Host "Nom attendu du poste"
        $Targets += [pscustomobject]@{ IP=$Ip; Name=$Name }
    } while ($true)
} else {
    $Targets = @([pscustomobject]@{ IP="localhost"; Name=$env:COMPUTERNAME })
}

foreach ($Target in $Targets) {
    try {
        if ($Target.IP -eq "localhost") {
            $Destination = "C:\ProgramData\GLPI"
            New-Item -ItemType Directory -Path $Destination -Force | Out-Null
            Copy-Item $LocalScript (Join-Path $Destination "Watchdog-GLPI-Agent.ps1") -Force

            $Action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument `
                '-NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\GLPI\Watchdog-GLPI-Agent.ps1"'
            $Trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
            $Principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
            $Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
            Register-ScheduledTask -TaskName "GLPI-Agent-Watchdog" -Action $Action `
                -Trigger $Trigger -Principal $Principal -Settings $Settings -Force | Out-Null
            Write-Host "Watchdog installé localement sur $env:COMPUTERNAME." -ForegroundColor Green
        } else {
            $Cred = Get-Credential -Message "Administrateur de $($Target.Name)"
            Test-WSMan -ComputerName $Target.IP | Out-Null
            $RemoteName = Invoke-Command -ComputerName $Target.IP -Credential $Cred -ScriptBlock { $env:COMPUTERNAME }
            if ($RemoteName -ine $Target.Name) { throw "Nom réel '$RemoteName' différent de '$($Target.Name)'." }

            $Session = New-PSSession -ComputerName $Target.IP -Credential $Cred
            try {
                $RemotePath = "C:\ProgramData\GLPI"
                Invoke-Command -Session $Session -ScriptBlock {
                    param($P)
                    New-Item -ItemType Directory -Path $P -Force | Out-Null
                } -ArgumentList $RemotePath
                Copy-Item $LocalScript -Destination "$RemotePath\Watchdog-GLPI-Agent.ps1" -ToSession $Session -Force

                Invoke-Command -Session $Session -ScriptBlock {
                    $Action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument `
                        '-NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\GLPI\Watchdog-GLPI-Agent.ps1"'
                    $Trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
                    $Principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
                    $Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
                    Register-ScheduledTask -TaskName "GLPI-Agent-Watchdog" -Action $Action `
                        -Trigger $Trigger -Principal $Principal -Settings $Settings -Force | Out-Null
                }
            } finally {
                Remove-PSSession $Session
            }
            Write-Host "Watchdog installé sur $($Target.Name)." -ForegroundColor Green
        }
    } catch {
        Write-Warning "Échec pour $($Target.Name) : $($_.Exception.Message)"
    }
}
