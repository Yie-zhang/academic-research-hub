[CmdletBinding()]
param(
    [string]$ConfigPath,
    [switch]$Force,
    [switch]$ResetSecret
)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Hub.Config.ps1')
. (Join-Path $PSScriptRoot 'Hub.Profile.ps1')

$root=Get-HubRoot
$example=Join-Path $root 'config\hub.config.example.psd1'
if(-not $ConfigPath){$ConfigPath=Join-Path $root 'config\hub.config.local.psd1'}

if((Test-Path -LiteralPath $ConfigPath) -and -not $Force){
    Write-Host "Local config already exists and was not overwritten: $ConfigPath"
}else{
    Copy-Item -LiteralPath $example -Destination $ConfigPath -Force
    Write-Host "Created local config: $ConfigPath"
}

$c=Import-PowerShellDataFile -LiteralPath $ConfigPath
$secret=if($c.ContainsKey('SecretFile') -and -not [string]::IsNullOrWhiteSpace([string]$c.SecretFile)){
    [Environment]::ExpandEnvironmentVariables([string]$c.SecretFile)
}else{Get-HubSecretPath}

$dir=Split-Path -Parent $secret
if(-not (Test-Path -LiteralPath $dir)){New-Item -ItemType Directory -Path $dir -Force|Out-Null}

if((Test-Path -LiteralPath $secret) -and -not $ResetSecret){
    Write-Host "Runtime API key file exists and was retained: $secret"
}else{
    $s=Read-Host 'Enter Runtime API Key (hidden)' -AsSecureString
    if(-not $s){throw 'No Runtime API Key was provided.'}
    ConvertFrom-SecureString $s | Set-Content -LiteralPath $secret -Encoding UTF8
    Write-Host "Stored Runtime API key with Windows DPAPI: $secret"
}

# Generate the local Windows DSH overlay using only non-secret runtime settings.
$patchConfig = @{
    Ports = @{
        AgentHelm = [int]$c.Ports.AgentHelm
        SecureTunnel = [int]$c.Ports.SecureTunnel
    }
}
$patch = Write-HubDshPatch -Config $patchConfig
Write-Host "Generated local Windows DSH overlay: $patch"

Write-Host ''
Write-Host 'Next steps:'
Write-Host '1. Run scripts\Install-AcademicResearchHubDependencies.ps1 (or -CheckOnly first).'
Write-Host '2. Edit config\hub.config.local.psd1 and replace YOUR_TUNNEL_ID with your Tunnel ID.'
Write-Host '3. Run scripts\Start-AcademicResearchHub.ps1.'
Write-Host ''
Write-Host 'This initializer does not create an OpenAI Secure MCP Tunnel.'
