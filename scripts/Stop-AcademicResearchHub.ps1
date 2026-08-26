[CmdletBinding()]
param(
    [string]$ConfigPath,
    [switch]$NoPrompt
)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Hub.Config.ps1')
. (Join-Path $PSScriptRoot 'Hub.Runtime.ps1')

try{
    $c=Import-HubConfig $ConfigPath
    $s=Get-HubState $c
    $running=@($s.Components|Where-Object Running)

    if($running.Count -eq 0){Write-Host 'Academic Research Hub is already stopped.';exit 0}

    $unsafe=@($running|Where-Object{-not $_.Verified})
    if($unsafe.Count -gt 0){
        Write-Host 'SAFETY STOP: at least one configured port is owned by an unverified process.'
        $unsafe|Select-Object Component,Port,PID,ProcessName|Format-Table -AutoSize
        Write-Host 'No processes were terminated.'
        exit 2
    }

    $running|Select-Object Component,Port,PID,ProcessName|Format-Table -AutoSize
    if(-not $NoPrompt){
        $answer=Read-Host 'Stop these verified Academic Research Hub processes? [y/N]'
        if($answer -notmatch '^(?i)y(?:es)?$'){Write-Host 'Cancelled.';exit 0}
    }

    $seen=@{}
    foreach($name in 'SecureTunnel','AgentHelm','DshWeb'){
        foreach($r in @($running|Where-Object Component -eq $name)){
            if($seen.ContainsKey([string]$r.PID)){continue}
            $p=Get-Process -Id $r.PID -ErrorAction SilentlyContinue
            if($p){
                Write-Host "Stopping $name on port $($r.Port), PID $($r.PID)..."
                Stop-Process -Id $r.PID -ErrorAction Stop
                $seen[[string]$r.PID]=$true
            }
        }
    }

    Start-Sleep 2
    $left=@()
    foreach($port in [int]$c.Ports.DshWeb,[int]$c.Ports.AgentHelm,[int]$c.Ports.SecureTunnel){
        $l=Get-HubListener $port
        if($l){$left+=$l}
    }
    if($left.Count -eq 0){Write-Host 'PASS: Academic Research Hub stopped successfully.';exit 0}

    Write-Warning 'Some configured listeners are still active.'
    $left|Select-Object Port,PID,Name|Format-Table -AutoSize
    exit 2
}catch{
    Write-Error $_.Exception.Message
    exit 1
}
