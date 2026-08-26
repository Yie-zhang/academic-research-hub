[CmdletBinding()]
param(
    [int]$DshWebPort = 47080,
    [int]$AgentHelmPort = 47081,
    [int]$SecureTunnelPort = 47082,
    [int]$StartupTimeoutSeconds = 60,
    [switch]$KeepArtifacts
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$installer = Join-Path $root 'scripts\Install-AcademicResearchHubDependencies.ps1'
$statusScript = Join-Path $root 'scripts\Status-AcademicResearchHub.ps1'
$stopScript = Join-Path $root 'scripts\Stop-AcademicResearchHub.ps1'

$tempRoot = Join-Path $env:TEMP ("arh-local-e2e-" + [Guid]::NewGuid().ToString('N'))
$tempDshHome = Join-Path $tempRoot 'dsh-home'
$configPath = Join-Path $tempRoot 'hub.config.local.psd1'
$patchPath = Join-Path $tempRoot 'local-only.patch.yml'
$pipeName = "agent-helm-e2e-" + [Guid]::NewGuid().ToString('N')
$dshProcess = $null
$oldDshHome = $env:DSH_HOME

function Get-TestListener {
    param([int]$Port)
    Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Assert-PortFree {
    param([int]$Port)
    $listener = Get-TestListener $Port
    if ($listener) {
        throw "Test port $Port is already in use by PID $($listener.OwningProcess)."
    }
}

function Wait-Port {
    param([int]$Port,[datetime]$Deadline)
    do {
        $listener = Get-TestListener $Port
        if ($listener) { return $listener }
        Start-Sleep -Milliseconds 500
    } until ((Get-Date) -ge $Deadline)
    return $null
}

function Stop-TestResiduals {
    param([string]$TempHome,[object]$DshProcess)
    foreach ($port in @($SecureTunnelPort,$AgentHelmPort,$DshWebPort)) {
        $listener = Get-TestListener $port
        if (-not $listener) { continue }

        $pidToStop = [int]$listener.OwningProcess
        $safe = $false

        if ($DshProcess -and $pidToStop -eq $DshProcess.Id) {
            $safe = $true
        } else {
            try {
                $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $pidToStop"
                $cmd = [string]$proc.CommandLine
                if ($cmd -and $cmd -match [regex]::Escape($TempHome)) {
                    $safe = $true
                }
            } catch {}
        }

        if ($safe) {
            Stop-Process -Id $pidToStop -Force -ErrorAction SilentlyContinue
        } else {
            Write-Warning "Residual listener on test port $port could not be tied to the isolated test. It was not terminated."
        }
    }
}

try {
    # Guard: never allow the harness to target the reference deployment ports.
    foreach ($reserved in @(3080,3457,3458)) {
        if ($reserved -eq $DshWebPort -or $reserved -eq $AgentHelmPort -or $reserved -eq $SecureTunnelPort) {
            throw "Refusing to run: a test port collides with reserved reference port $reserved."
        }
    }

    foreach ($port in @($DshWebPort,$AgentHelmPort,$SecureTunnelPort)) {
        Assert-PortFree $port
    }

    New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
    $env:DSH_HOME = $tempDshHome

    Write-Host "TEST_DSH_HOME=$tempDshHome"
    Write-Host 'Installing pinned integration into isolated DSH profile...'

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer
    if ($LASTEXITCODE -ne 0) {
        throw "Isolated dependency installation failed with exit code $LASTEXITCODE."
    }

    $config = @"
@{
    TunnelId = 'LOCAL_ONLY_E2E'
    Ports = @{
        DshWeb = $DshWebPort
        AgentHelm = $AgentHelmPort
        SecureTunnel = $SecureTunnelPort
    }
    Proxy = @{
        Enabled = `$false
        Url = ''
    }
    Timeouts = @{
        PortsSeconds = 30
        ReadySeconds = 5
        ControlPlaneSeconds = 5
    }
}
"@
    Set-Content -LiteralPath $configPath -Value $config -Encoding UTF8

    $patch = @"
# Isolated local-only E2E overlay. No OpenAI credentials are used.
- id: dsh-with-chatgpt
  name: "@beforewave/dsh-with-chatgpt"
  config:
    daemonMode: auto
    daemonSocket: '\\.\pipe\$pipeName'
    adapterId: dsh
    host: 127.0.0.1
    port: $AgentHelmPort
    tokenFile: ''
    tokenEnv: AGENT_HELM_TOKEN
    tunnelEnabled: false
    tunnelIdEnv: CONTROL_PLANE_TUNNEL_ID
    tunnelApiKeyEnv: CONTROL_PLANE_API_KEY
    tunnelProxyEnv: HTTPS_PROXY
    tunnelPollTimeoutMs: 30000
    tunnelPollDeadlineGuardrailMs: 3000
    tunnelHealthListenAddr: 127.0.0.1:$SecureTunnelPort
"@
    Set-Content -LiteralPath $patchPath -Value $patch -Encoding UTF8

    $dshCmd = Get-Command dsh -ErrorAction Stop
    if ($dshCmd.Source -match '(?i)\.ps1$') {
        $dshProcess = Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @(
                '-NoProfile','-ExecutionPolicy','Bypass','-File',$dshCmd.Source,
                '--profile','web','--patch',$patchPath,
                '--port',[string]$DshWebPort,'--no-open'
            ) -PassThru -WindowStyle Hidden
    } else {
        $dshProcess = Start-Process -FilePath $dshCmd.Source `
            -ArgumentList @(
                '--profile','web','--patch',$patchPath,
                '--port',[string]$DshWebPort,'--no-open'
            ) -PassThru -WindowStyle Hidden
    }

    Write-Host "DSH_PID=$($dshProcess.Id)"
    $deadline = (Get-Date).AddSeconds($StartupTimeoutSeconds)

    $dshListener = Wait-Port $DshWebPort $deadline
    if (-not $dshListener) {
        if ($dshProcess.HasExited) {
            throw "DSH exited before opening port $DshWebPort (exit code $($dshProcess.ExitCode))."
        }
        throw "Timed out waiting for DSH Web on port $DshWebPort."
    }

    $helmListener = Wait-Port $AgentHelmPort $deadline
    if (-not $helmListener) {
        throw "Timed out waiting for Agent Helm on port $AgentHelmPort."
    }

    if (Get-TestListener $SecureTunnelPort) {
        throw "Secure Tunnel unexpectedly opened port $SecureTunnelPort in local-only mode."
    }

    Write-Host 'LOCAL_RUNTIME_START_PASS'
    Write-Host "DSH_WEB_PID=$($dshListener.OwningProcess)"
    Write-Host "AGENT_HELM_PID=$($helmListener.OwningProcess)"
    Write-Host 'SECURE_TUNNEL=INTENTIONALLY_DISABLED'

    $statusOutput = & powershell.exe -NoProfile -ExecutionPolicy Bypass `
        -File $statusScript -ConfigPath $configPath 2>&1
    $statusExit = $LASTEXITCODE
    $statusText = ($statusOutput | ForEach-Object { [string]$_ }) -join "`n"
    Write-Host '=== STATUS ==='
    Write-Host $statusText
    Write-Host "STATUS_EXIT=$statusExit"

    if ($statusExit -ne 2 -or $statusText -notmatch 'Overall Status:\s+DEGRADED') {
        throw 'Status did not classify the intentionally partial local runtime as DEGRADED.'
    }

    Write-Host 'STATUS_DEGRADED_PASS'

    $stopOutput = & powershell.exe -NoProfile -ExecutionPolicy Bypass `
        -File $stopScript -ConfigPath $configPath -NoPrompt 2>&1
    $stopExit = $LASTEXITCODE
    $stopText = ($stopOutput | ForEach-Object { [string]$_ }) -join "`n"
    Write-Host '=== STOP ==='
    Write-Host $stopText
    Write-Host "STOP_EXIT=$stopExit"

    if ($stopExit -ne 0) {
        throw "Stop script failed in isolated local E2E with exit code $stopExit."
    }

    Start-Sleep 2
    $remaining = @()
    foreach ($port in @($DshWebPort,$AgentHelmPort,$SecureTunnelPort)) {
        if (Get-TestListener $port) { $remaining += $port }
    }
    if ($remaining.Count -gt 0) {
        throw "Test listener(s) remained after Stop: $($remaining -join ', ')."
    }

    Write-Host 'STOP_CLEANUP_PASS'
    Write-Host 'LOCAL_RUNTIME_E2E_PASS'
}
finally {
    Stop-TestResiduals -TempHome $tempDshHome -DshProcess $dshProcess

    if ($null -eq $oldDshHome) {
        Remove-Item Env:DSH_HOME -ErrorAction SilentlyContinue
    } else {
        $env:DSH_HOME = $oldDshHome
    }

    if (-not $KeepArtifacts -and (Test-Path -LiteralPath $tempRoot)) {
        Start-Sleep 1
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    } elseif ($KeepArtifacts) {
        Write-Host "Artifacts retained: $tempRoot"
    }
}
