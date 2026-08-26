[CmdletBinding()]
param([string]$ConfigPath)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Hub.Config.ps1')
. (Join-Path $PSScriptRoot 'Hub.Runtime.ps1')

try{
    $c=Import-HubConfig $ConfigPath
    $s=Get-HubState $c

    Write-Host ''
    Write-Host 'Academic Research Hub Status'
    Write-Host '============================'
    Write-Host "Overall Status: $($s.State)"
    Write-Host "Reason: $($s.Reason)"
    Write-Host ''

    $s.Components|Select-Object Component,Port,Running,PID,ProcessName,Verified|Format-Table -AutoSize
    Write-Host "Tunnel local readiness: $($s.TunnelReady)"
    if($null -eq $s.Poll){Write-Host 'Control-plane poll: not observed'}else{Write-Host "Control-plane poll timestamp: $($s.Poll)"}
    Write-Host ''

    switch($s.State){
        'STOPPED' { Write-Host 'Recovery: initialize/configure the Hub, then run Start-AcademicResearchHub.ps1.'; exit 3 }
        'STARTING' { Write-Host 'Recovery: wait briefly and run Status again. If persistent, inspect tunnel logs/UI before restarting.'; exit 2 }
        'DEGRADED' {
            Write-Host 'Recovery: do not start a second instance.'
            if($s.Unsafe){Write-Host 'At least one listener is unverified; do not terminate it automatically.'}
            else{Write-Host 'Use Stop-AcademicResearchHub.ps1 to stop verified Hub processes, then start cleanly.'}
            exit 2
        }
        'HEALTHY' { Write-Host 'No action required.'; exit 0 }
    }
}catch{
    Write-Error $_.Exception.Message
    exit 1
}
