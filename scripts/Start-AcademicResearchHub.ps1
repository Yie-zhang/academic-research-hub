[CmdletBinding()]
param([string]$ConfigPath)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Hub.Config.ps1')
. (Join-Path $PSScriptRoot 'Hub.Profile.ps1')
. (Join-Path $PSScriptRoot 'Hub.Runtime.ps1')

$exitCode = 0
$ptr = [IntPtr]::Zero
$plain = $null
$dshProc = $null
$oldProxy = $env:HTTPS_PROXY

try {
    $c = Import-HubConfig $ConfigPath

    foreach ($cmd in 'dsh','serena','tunnel-client') {
        if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "Required command not found: $cmd" }
    }
    if (-not (Test-Path -LiteralPath $c.SecretFile -PathType Leaf)) { throw "Runtime API key file not found: $($c.SecretFile)" }
    Test-HubProxy $c.Proxy

    $integration = Test-HubDshIntegration
    if (-not $integration.PluginOK -or -not $integration.AgentHelmOK) {
        throw "Tested DSH integration is not installed. Run scripts\Install-AcademicResearchHubDependencies.ps1 first."
    }

    $s = Get-HubState $c
    if ($s.State -eq 'HEALTHY') {
        Write-Host 'Academic Research Hub is already HEALTHY.'
    } elseif ($s.State -ne 'STOPPED') {
        # STARTING or DEGRADED: never launch a second instance over a partial/conflicted runtime.
        Write-Host "Overall Status: $($s.State)"
        Write-Host $s.Reason
        $s.Components | Select-Object Component,Port,Running,PID,ProcessName,Verified | Format-Table -AutoSize
        Write-Host 'Startup refused: do not start a second instance over a partial or conflicted runtime.'
        Write-Host 'Run Status-AcademicResearchHub.ps1 for recovery guidance, or Stop-AcademicResearchHub.ps1 to stop verified processes.'
        $exitCode = 2
    } else {
        # Regenerate the local overlay every start so configured ports stay in sync.
        $patch = Write-HubDshPatch -Config $c

        # Decrypt the Runtime API Key in memory only, then export control-plane env vars.
        $secure = Get-Content -LiteralPath $c.SecretFile -Raw | ConvertTo-SecureString
        $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
        $env:CONTROL_PLANE_API_KEY = $plain
        $env:CONTROL_PLANE_TUNNEL_ID = [string]$c.TunnelId
        if ([bool]$c.Proxy.Enabled) { $env:HTTPS_PROXY = [string]$c.Proxy.Url }

        # Launch the DSH web profile in the background so the readiness/poll wait
        # loops below can observe the composed Agent Helm + Tunnel stack coming up.
        # `dsh` may resolve to dsh.ps1 (needs a PowerShell host) or a dsh.cmd/.exe shim.
        $dshCmd = Get-Command dsh -ErrorAction Stop
        $dshLaunch = $dshCmd.Source
        if ($dshLaunch -match '(?i)\.ps1$') {
            $hostPath = (Get-Process -Id $PID).Path
            if ([string]::IsNullOrWhiteSpace($hostPath)) { $hostPath = Join-Path $PSHOME 'powershell.exe' }
            $dshProc = Start-Process -FilePath $hostPath `
                -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',$dshLaunch,'--profile','web','--patch',$patch,'--port',[string]$c.Ports.DshWeb,'--no-open') `
                -PassThru -WindowStyle Hidden
        } else {
            $dshProc = Start-Process -FilePath $dshLaunch -ArgumentList @('--profile','web','--patch',$patch,'--port',[string]$c.Ports.DshWeb,'--no-open') -PassThru -WindowStyle Hidden
        }
        Write-Host "Launched DSH web profile in background (PID $($dshProc.Id))."

        # 1) Wait for all configured component ports.
        $deadline = (Get-Date).AddSeconds([int]$c.Timeouts.PortsSeconds)
        $all = $false
        do {
            Start-Sleep 1
            $s = Get-HubState $c
            $all = (@($s.Components | Where-Object Running).Count -eq 3)
        } until ($all -or (Get-Date) -ge $deadline)
        if (-not $all) {
            Write-Warning "Startup timeout: not all configured component ports became available within $($c.Timeouts.PortsSeconds)s."
            Write-Host 'Overall Status: DEGRADED'
            $exitCode = 2
        } else {
            # 2) Wait for local readiness on the Secure Tunnel.
            $deadline = (Get-Date).AddSeconds([int]$c.Timeouts.ReadySeconds)
            $ready = $false
            do {
                $ready = Test-HubReady ([int]$c.Ports.SecureTunnel)
                if (-not $ready) { Start-Sleep 1 }
            } until ($ready -or (Get-Date) -ge $deadline)

            if (-not $ready) {
                Write-Warning 'All ports are listening, but Secure Tunnel local readiness (/readyz) timed out.'
                Write-Host 'Overall Status: DEGRADED'
                $exitCode = 2
            } else {
                # 3) Wait for a successful control-plane poll (metric > 0).
                $deadline = (Get-Date).AddSeconds([int]$c.Timeouts.ControlPlaneSeconds)
                $poll = $null
                do {
                    $poll = Get-HubPoll ([int]$c.Ports.SecureTunnel)
                    if ($null -eq $poll -or $poll -le 0) { Start-Sleep 1 }
                } until (($null -ne $poll -and $poll -gt 0) -or (Get-Date) -ge $deadline)

                if ($null -eq $poll -or $poll -le 0) {
                    Write-Warning 'Local readiness succeeded, but no successful control-plane poll was observed before timeout.'
                    Write-Host 'Overall Status: STARTING'
                    Write-Host 'The tunnel is up locally but has not yet completed a control-plane poll. Check tunnel connectivity, TunnelId, and the OpenAI console.'
                    $exitCode = 2
                } else {
                    Write-Host 'Overall Status: HEALTHY'
                    Write-Host 'Local readiness and OpenAI control-plane polling have both succeeded.'
                }
            }
        }
    }
} catch {
    Write-Error $_.Exception.Message
    $exitCode = 1
} finally {
    # Guaranteed credential cleanup even on failure.
    if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
    $plain = $null
    Remove-Item Env:CONTROL_PLANE_API_KEY -ErrorAction SilentlyContinue
    Remove-Item Env:CONTROL_PLANE_TUNNEL_ID -ErrorAction SilentlyContinue
    if ([string]::IsNullOrEmpty($oldProxy)) { Remove-Item Env:HTTPS_PROXY -ErrorAction SilentlyContinue } else { $env:HTTPS_PROXY = $oldProxy }
}

exit $exitCode
