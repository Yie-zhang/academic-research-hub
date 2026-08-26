[CmdletBinding()]
param()

$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$fails=New-Object System.Collections.Generic.List[string]
$passes=New-Object System.Collections.Generic.List[string]

function Pass([string]$m){$passes.Add($m)}
function Fail([string]$m){$fails.Add($m)}

$required=@(
 'README.md','SECURITY.md','CONTRIBUTING.md','LICENSE','THIRD_PARTY.md','CHANGELOG.md','SUPPORT.md','CODE_OF_CONDUCT.md','.gitignore','.github\workflows\ci.yml','.github\dependabot.yml','.github\PULL_REQUEST_TEMPLATE.md','.github\ISSUE_TEMPLATE\bug_report.yml','.github\ISSUE_TEMPLATE\feature_request.yml','.github\ISSUE_TEMPLATE\config.yml',
 'config\hub.config.example.psd1',
 'docs\ARCHITECTURE.md','docs\SECURITY_MODEL.md','docs\INSTALL_WINDOWS.md','docs\TESTING.md','docs\TROUBLESHOOTING.md','docs\RELEASE_CHECKLIST.md','docs\MIGRATION_STORY.md',
 'examples\dsh.web.windows.patch.example.yml',
 'scripts\Hub.Config.ps1','scripts\Hub.Profile.ps1','scripts\Hub.Runtime.ps1',
 'scripts\Install-AcademicResearchHubDependencies.ps1',
 'scripts\Initialize-AcademicResearchHub.ps1',
 'scripts\Start-AcademicResearchHub.ps1',
 'scripts\Status-AcademicResearchHub.ps1',
 'scripts\Stop-AcademicResearchHub.ps1',
 'scripts\Test-AcademicResearchHub.ps1',
 'tests\Invoke-LocalRuntimeE2E.ps1','tests\validate_github_yaml.py'
)
foreach($r in $required){
    if(Test-Path -LiteralPath (Join-Path $root $r) -PathType Leaf){Pass "exists: $r"}else{Fail "missing: $r"}
}

$gi=Get-Content -LiteralPath (Join-Path $root '.gitignore') -Raw
foreach($p in 'hub.config.local.psd1','*.dpapi','*.key','*.token','.env*','logs/','runtime/','.serena/','*.log'){
    if($gi -match [regex]::Escape($p)){Pass ".gitignore: $p"}else{Fail ".gitignore missing: $p"}
}

$ex=Get-Content -LiteralPath (Join-Path $root 'config\hub.config.example.psd1') -Raw
if($ex -match "TunnelId\s*=\s*'YOUR_TUNNEL_ID'"){Pass 'public TunnelId placeholder'}else{Fail 'TunnelId placeholder missing'}

foreach($f in @(Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Filter '*.ps1' -File) + @(Get-ChildItem -LiteralPath (Join-Path $root 'tests') -Filter '*.ps1' -File)){
    $tokens=$null;$errors=$null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors)
    if($errors.Count -eq 0){Pass "parse: $($f.Name)"}else{foreach($e in $errors){Fail "parse $($f.Name): $($e.Message)"}}
}

$profileText=Get-Content -LiteralPath (Join-Path $root 'scripts\Hub.Profile.ps1') -Raw
if(($profileText -match [regex]::Escape('$script:HubDshPluginPackage = ''@beforewave/dsh-with-chatgpt''')) -and
   ($profileText -match [regex]::Escape('$script:HubDshPluginVersion = ''0.1.2'''))){
    Pass 'pinned DSH integration 0.1.2'
}else{
    Fail 'DSH integration version pin missing'
}
if($profileText -match 'agent-helm-daemon'){Pass 'Windows named-pipe overlay'}else{Fail 'Windows named-pipe overlay missing'}
if($profileText -match 'runtime\\dsh\.web\.windows\.local\.patch\.yml'){Pass 'local generated DSH patch path'}else{Fail 'generated DSH patch path missing'}

$startText=Get-Content -LiteralPath (Join-Path $root 'scripts\Start-AcademicResearchHub.ps1') -Raw
if($startText -match '(?s)finally\s*\{.*CONTROL_PLANE_API_KEY.*CONTROL_PLANE_TUNNEL_ID'){Pass 'credential cleanup finally'}else{Fail 'credential cleanup finally missing'}
if(($startText -match [regex]::Escape("'--profile','web','--patch'")) -and ($startText -match [regex]::Escape('$patch'))){Pass 'DSH start uses local patch'}else{Fail 'DSH start does not use local patch'}
if(($startText -match [regex]::Escape("'--port'")) -and ($startText -match [regex]::Escape('Ports.DshWeb'))){Pass 'DSH web port is wired from config'}else{Fail 'DSH web port is not wired from config'}

$files=Get-ChildItem -LiteralPath $root -Recurse -File|Where-Object{
    ($_.FullName -notmatch '[\\/]\.git[\\/]') -and
    (($_.Extension -in '.ps1','.psd1','.md','.txt','.yml','.yaml','.json') -or $_.Name -eq '.gitignore')
}
foreach($f in $files){
    $text=Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
    if($null -eq $text){continue}
    $rel=$f.FullName.Substring($root.Length).TrimStart('\','/')
    if($text -match 'tunnel_[0-9a-f]{20,}'){Fail "real-looking Tunnel ID: $rel"}
    if($text -match '(?im)CONTROL_PLANE_API_KEY\s*=\s*["''][^"'']+["'']'){Fail "literal API key assignment: $rel"}
    if($text -match '(?i)[A-Za-z]:\\Users\\[^\\\s"''`]+'){Fail "machine-specific user path: $rel"}
}

if($fails.Count -eq 0){
    Write-Host "PASS: $($passes.Count) static/public-safety checks passed."
    exit 0
}
Write-Host "FAIL: $($fails.Count) check(s) failed."
foreach($f in $fails){Write-Host " - $f"}
exit 1
