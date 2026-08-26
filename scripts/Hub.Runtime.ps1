Set-StrictMode -Version 2.0

function Get-HubListener {
    param([int]$Port)
    $c=Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $c) { return $null }
    try { $p=Get-CimInstance Win32_Process -Filter "ProcessId = $($c.OwningProcess)" } catch { $p=$null }
    [PSCustomObject]@{
        Port=$Port; PID=[int]$c.OwningProcess
        Name=if($p){[string]$p.Name}else{'<unknown>'}
        Cmd=if($p){[string]$p.CommandLine}else{''}
        Exe=if($p){[string]$p.ExecutablePath}else{''}
    }
}

function Test-HubProcess {
    param([string]$Component,$Listener)
    $n=$Listener.Name;$c=$Listener.Cmd;$e=$Listener.Exe
    switch($Component){
        'DshWeb' { return (($n -match '^(node|dsh)(\.exe)?$') -and (($c -match '(?i)\bdsh\b') -or ($e -match '(?i)[\\/]dsh[\\/]'))) }
        'AgentHelm' { return (($n -match '^(node|agent-helm)(\.exe)?$') -and (($c -match '(?i)agent-helm') -or ($e -match '(?i)agent-helm'))) }
        'SecureTunnel' { return (($n -match '(?i)^tunnel-client(\.exe)?$') -or ($c -match '(?i)tunnel-client') -or ($e -match '(?i)tunnel-client')) }
    }
    return $false
}

function Test-HubReady {
    param([int]$Port)
    try {
        $r=Invoke-WebRequest "http://127.0.0.1:$Port/readyz" -UseBasicParsing -TimeoutSec 5
        return ($r.StatusCode -eq 200)
    } catch { return $false }
}

function Get-HubPoll {
    param([int]$Port)
    try {
        $m=(Invoke-WebRequest "http://127.0.0.1:$Port/metrics" -UseBasicParsing -TimeoutSec 5).Content
        foreach($line in ($m -split "`r?`n")){
            if($line -match '^commands_poll_last_successful_timestamp_seconds(?:\{[^}]*\})?\s+([-+]?[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?)\s*$'){ return [double]$Matches[1] }
        }
    } catch {}
    return $null
}

function Get-HubState {
    param($Config)
    $defs=@(
        @{Name='DshWeb';Port=[int]$Config.Ports.DshWeb},
        @{Name='AgentHelm';Port=[int]$Config.Ports.AgentHelm},
        @{Name='SecureTunnel';Port=[int]$Config.Ports.SecureTunnel}
    )
    $rows=foreach($d in $defs){
        $l=Get-HubListener $d.Port
        [PSCustomObject]@{
            Component=$d.Name;Port=$d.Port;Running=[bool]$l
            PID=if($l){$l.PID}else{$null}
            ProcessName=if($l){$l.Name}else{''}
            Verified=if($l){Test-HubProcess $d.Name $l}else{$false}
        }
    }
    $running=@($rows|Where-Object Running).Count
    $unsafe=@($rows|Where-Object {$_.Running -and -not $_.Verified}).Count -gt 0
    $ready=$false;$poll=$null
    $tunnelRow=$rows|Where-Object Component -eq 'SecureTunnel'
    if($tunnelRow.Running -and $tunnelRow.Verified){
        $ready=Test-HubReady ([int]$Config.Ports.SecureTunnel)
        $poll=Get-HubPoll ([int]$Config.Ports.SecureTunnel)
    }
    if($running -eq 0){$state='STOPPED';$reason='No Hub component ports are listening.'}
    elseif($unsafe){$state='DEGRADED';$reason='A configured port is owned by an unverified process.'}
    elseif($running -lt 3){$state='DEGRADED';$reason='Only part of the Hub is running.'}
    elseif(-not $ready){$state='STARTING';$reason='All ports are listening but the tunnel is not locally ready.'}
    elseif($null -eq $poll -or $poll -le 0){$state='STARTING';$reason='Local readiness succeeded but no successful control-plane poll is visible yet.'}
    else{$state='HEALTHY';$reason='All components are verified and control-plane polling has succeeded.'}
    [PSCustomObject]@{State=$state;Reason=$reason;Components=$rows;TunnelReady=$ready;Poll=$poll;Unsafe=$unsafe}
}
