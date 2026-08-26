[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [switch]$CheckOnly,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Hub.Config.ps1')
. (Join-Path $PSScriptRoot 'Hub.Profile.ps1')

function Get-CommandVersionText {
    param([string]$Command,[string[]]$Arguments=@('--version'))
    try {
        $out = & $Command @Arguments 2>&1 | Select-Object -First 3
        return (($out | ForEach-Object { [string]$_ }) -join ' ').Trim()
    } catch {
        return ''
    }
}

function Initialize-HubDshWebProfile {
    & dsh plugin --profile web list --depth 0 | Out-Null
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        throw "Unable to initialize the DSH web profile (exit code $LASTEXITCODE)."
    }
}

function Grant-HubDshBuildApproval {
    Initialize-HubDshWebProfile

    $workspaceFile = Join-Path (Get-HubDshHome) 'profiles\web\pnpm-workspace.yaml'
    if (-not (Test-Path -LiteralPath $workspaceFile -PathType Leaf)) {
        throw "DSH web profile workspace config not found after initialization: $workspaceFile"
    }

    $text = Get-Content -LiteralPath $workspaceFile -Raw
    $packagePattern = "(?m)^\s*['""]?@beforewave/dsh-with-chatgpt['""]?\s*:\s*true\s*$"
    if ($text -match $packagePattern) {
        Write-Host 'PASS: DSH build approval is already present.'
        return
    }

    $entry = "  '@beforewave/dsh-with-chatgpt': true"
    if ($text -match '(?m)^allowBuilds:\s*$') {
        $text = [regex]::Replace(
            $text,
            '(?m)^allowBuilds:\s*$',
            "allowBuilds:`r`n$entry",
            1
        )
    } else {
        if (-not $text.EndsWith("`n")) { $text += "`r`n" }
        $text += "`r`nallowBuilds:`r`n$entry`r`n"
    }

    Set-Content -LiteralPath $workspaceFile -Value $text -Encoding UTF8
    Write-Host "Added minimal DSH build approval for $($script:HubDshPluginPackage)."
}

$required = @('node','dsh','serena','tunnel-client')
$missing = @($required | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) })
if ($missing.Count -gt 0) {
    throw "Missing prerequisite command(s): $($missing -join ', '). Install them from their upstream projects before continuing."
}

$nodeText = Get-CommandVersionText 'node'
if ($nodeText -notmatch 'v(\d+)\.') { throw "Unable to determine Node.js version: $nodeText" }
if ([int]$Matches[1] -lt 22) { throw "Node.js 22+ is required. Detected: $nodeText" }

Write-Host "Node.js:       $nodeText"
Write-Host "DSH:           $(Get-CommandVersionText 'dsh')"
Write-Host "Serena:        $(Get-CommandVersionText 'serena')"
Write-Host "tunnel-client: $(Get-CommandVersionText 'tunnel-client')"
Write-Host ''

$state = Test-HubDshIntegration
if ($state.PluginOK -and $state.AgentHelmOK -and -not $Force) {
    Write-Host "PASS: $($state.PluginPackage) $($state.PluginInstalledVersion) is installed."
    Write-Host "PASS: $($state.AgentHelmPackage) $($state.AgentHelmInstalledVersion) is installed."
    exit 0
}

if ($CheckOnly) {
    Write-Host 'Dependency check did not match the tested integration baseline.'
    Write-Host "Expected plugin:    $($state.PluginPackage) $($state.PluginExpectedVersion)"
    Write-Host "Installed plugin:   $($state.PluginInstalledVersion)"
    Write-Host "Expected AgentHelm: $($state.AgentHelmPackage) $($state.AgentHelmExpectedVersion)"
    Write-Host "Installed AgentHelm:$($state.AgentHelmInstalledVersion)"
    exit 2
}

$spec = "$($script:HubDshPluginPackage)@$($script:HubDshPluginVersion)"
if ($PSCmdlet.ShouldProcess("DSH web profile", "Approve build script and install $spec")) {
    Grant-HubDshBuildApproval

    & dsh plugin --profile web add $spec
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        throw "DSH plugin installation failed with exit code $LASTEXITCODE."
    }
}

$state = Test-HubDshIntegration
if (-not $state.PluginOK -or -not $state.AgentHelmOK) {
    throw 'Plugin installation completed but the tested integration versions could not be verified.'
}

Write-Host "PASS: installed $($state.PluginPackage) $($state.PluginInstalledVersion)."
Write-Host "PASS: installed $($state.AgentHelmPackage) $($state.AgentHelmInstalledVersion)."
