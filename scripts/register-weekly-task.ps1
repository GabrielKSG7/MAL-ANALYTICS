<#
  Registra no Agendador de Tarefas do Windows a coleta semanal do MAL Analytics.

  Uso (PowerShell, uma vez):
      .\scripts\register-weekly-task.ps1                 # Windows: domingo, 10:17
      .\scripts\register-weekly-task.ps1 -Wsl            # roda no WSL (scripts/weekly.sh)
      .\scripts\register-weekly-task.ps1 -Wsl -Distro Ubuntu-24.04 -WslProject "~/projetos/MAL-ANALYTICS"
      .\scripts\register-weekly-task.ps1 -Day Saturday -At "09:43"
      .\scripts\register-weekly-task.ps1 -Remove         # desfaz

  Sem -Wsl, a tarefa roda `tasks.ps1 weekly` (coleta + build) com o seu usuário.
  Com -Wsl, a tarefa chama `wsl.exe` e roda `scripts/weekly.sh` dentro da distro Linux
  (mesmas etapas, banco definido no .env do projeto no Linux).
  Em ambos os casos roda só quando você está logado; se o computador estiver desligado
  no horário, ela roda assim que ele ligar. Logs em logs\ (ou logs/ no Linux).
  Registrar de novo substitui a tarefa anterior (mesmo nome).
#>
param(
    [ValidateSet("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")]
    [string]$Day = "Sunday",
    [string]$At = "10:17",
    [switch]$Wsl,
    [string]$Distro = "Ubuntu-24.04",
    [string]$WslProject = "~/projetos/MAL-ANALYTICS",
    [switch]$Remove
)

$Name = "MAL Analytics - coleta semanal"
$Root = Split-Path -Parent $PSScriptRoot

if ($Remove) {
    Unregister-ScheduledTask -TaskName $Name -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Tarefa removida: $Name"
    return
}

if ($Wsl) {
    $Action = New-ScheduledTaskAction -Execute "wsl.exe" `
        -Argument "-d $Distro -- bash -lc `"$WslProject/scripts/weekly.sh`""
    $Description = "Coleta semanal e build do MAL Analytics (WSL: $Distro, $WslProject)"
    $LogHint = "$WslProject/logs (no Linux)"
} else {
    $Action = New-ScheduledTaskAction -Execute "powershell.exe" `
        -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Root\scripts\tasks.ps1`" weekly" `
        -WorkingDirectory $Root
    $Description = "Coleta semanal (temporadas recentes + lista) e build do MAL Analytics"
    $LogHint = "$Root\logs"
}

$Trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $Day -At $At
$Settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 4)

Register-ScheduledTask -TaskName $Name -Action $Action -Trigger $Trigger -Settings $Settings `
    -Description $Description -Force | Out-Null

Write-Host "Agendado: $Name - toda $Day às $At."
if ($Wsl) { Write-Host "Modo WSL: $Distro -> $WslProject/scripts/weekly.sh" }
Write-Host "Testar agora:  Start-ScheduledTask -TaskName '$Name'   (log em $LogHint)"
