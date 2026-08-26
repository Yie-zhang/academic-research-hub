Set-StrictMode -Version 2.0

function Get-HubRoot { Split-Path -Parent $PSScriptRoot }
function Get-HubConfigPath { Join-Path (Get-HubRoot) 'config\hub.config.local.psd1' }

function Get-HubSecretPath {
    if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is not defined.' }
    Join-Path $env:LOCALAPPDATA 'AcademicResearchHub\runtime-key.dpapi'
}

function Import-HubConfig {
    param([string]$ConfigPath)
    if ([string]::IsNullOrWhiteSpace($ConfigPath)) { $ConfigPath=Get-HubConfigPath }
    if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
        throw "Local config not found: $ConfigPath. Run Initialize-AcademicResearchHub.ps1 first."
    }
    $c=Import-PowerShellDataFile -LiteralPath $ConfigPath
    if (-not $c -or [string]::IsNullOrWhiteSpace([string]$c.TunnelId) -or $c.TunnelId -eq 'YOUR_TUNNEL_ID') {
        throw 'TunnelId is not configured in config\hub.config.local.psd1.'
    }
    if (-not $c.Ports) { throw 'Config is missing Ports.' }
    foreach ($n in 'DshWeb','AgentHelm','SecureTunnel') {
        if (-not $c.Ports.ContainsKey($n)) { throw "Config is missing Ports.$n." }
        $p=[int]$c.Ports[$n]
        if ($p -lt 1 -or $p -gt 65535) { throw "Invalid port for $n`: $p" }
    }
    if (-not $c.Proxy) { $c.Proxy=@{Enabled=$false;Url=''} }
    if (-not $c.Proxy.ContainsKey('Enabled')) { $c.Proxy.Enabled=$false }
    if (-not $c.Proxy.ContainsKey('Url')) { $c.Proxy.Url='' }
    if (-not $c.Timeouts) { $c.Timeouts=@{} }
    $defaults=@{PortsSeconds=40;ReadySeconds=30;ControlPlaneSeconds=30}
    foreach($n in $defaults.Keys){if(-not $c.Timeouts.ContainsKey($n)){$c.Timeouts[$n]=$defaults[$n]}}
    if (-not $c.ContainsKey('SecretFile') -or [string]::IsNullOrWhiteSpace([string]$c.SecretFile)) {
        $c.SecretFile=Get-HubSecretPath
    } else {
        $c.SecretFile=[Environment]::ExpandEnvironmentVariables([string]$c.SecretFile)
    }
    return $c
}

function Test-HubProxy {
    param($Proxy)
    if (-not [bool]$Proxy.Enabled) { return }
    if ([string]::IsNullOrWhiteSpace([string]$Proxy.Url)) { throw 'Proxy is enabled but Proxy.Url is empty.' }
    try { $u=[Uri][string]$Proxy.Url } catch { throw "Invalid Proxy.Url: $($Proxy.Url)" }
    $p=$u.Port
    if ($p -le 0) { if ($u.Scheme -eq 'https') {$p=443} else {$p=80} }
    $r=Test-NetConnection -ComputerName $u.Host -Port $p -WarningAction SilentlyContinue
    if (-not $r.TcpTestSucceeded) { throw "Proxy is unreachable: $($u.Host):$p" }
}
