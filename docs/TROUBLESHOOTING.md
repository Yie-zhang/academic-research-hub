# Troubleshooting

This guide covers failures that are specific to the Windows reference architecture.

Before changing or terminating processes, run:

```powershell
.\scripts\Status-AcademicResearchHub.ps1
```

The lifecycle scripts intentionally refuse to kill listeners that they cannot verify as Academic Research Hub processes.

## Start reports that configured ports are already occupied

Do not start another instance over an existing or partial runtime.

A common degraded state is:

```text
DSH Web        RUNNING
Agent Helm     STOPPED
Secure Tunnel  STOPPED
```

This can happen when `dsh web` was started separately from the Hub lifecycle.

Use the status script to inspect the owning PIDs and process names. If all running listeners are verified Hub processes, use:

```powershell
.\scripts\Stop-AcademicResearchHub.ps1
```

Then start again through:

```powershell
.\scripts\Start-AcademicResearchHub.ps1
```

If a configured port belongs to an unverified process, the Hub will report a safety stop. Investigate that process manually rather than terminating it automatically.

## `/readyz` succeeds but the Hub is not `HEALTHY`

Local readiness is not the same as successful OpenAI control-plane communication.

The Hub requires both:

```text
/readyz = HTTP 200
commands_poll_last_successful_timestamp_seconds > 0
```

If `/readyz` succeeds but the control-plane metric is missing or zero, the state remains `STARTING`.

Check:

- whether the machine can reach the OpenAI control plane;
- whether an explicitly configured proxy is reachable;
- whether the Tunnel ID belongs to the intended tunnel;
- whether the Runtime API Key has the required tunnel permissions.

A short delay immediately after startup can be normal. Persistent `poll = 0` is not treated as a successful connection.

## DSH or Agent Helm fails on Windows with a Unix-socket error

The tested integration package defaults to an empty `daemonSocket`. On Windows, the reference architecture uses a named pipe:

```text
\\.\pipe\agent-helm-daemon
```

Academic Research Hub generates this setting as a local DSH `--patch` overlay. It does not require editing the user's permanent DSH profile.

If the generated overlay is missing, rerun initialization or remove the ignored `runtime/` directory and start again.

## `ERR_PNPM_IGNORED_BUILDS` while installing `@beforewave/dsh-with-chatgpt`

Modern pnpm releases can block dependency build scripts until explicitly allowed.

Use the repository installer instead of manually adding the plugin:

```powershell
.\scripts\Install-AcademicResearchHubDependencies.ps1
```

The installer adds a minimal build approval only for:

```text
@beforewave/dsh-with-chatgpt
```

It does not approve unrelated packages.

## Dependency version check fails

Inspect the tested baseline:

```powershell
.\scripts\Install-AcademicResearchHubDependencies.ps1 -CheckOnly
```

The current reference integration pins:

```text
@beforewave/dsh-with-chatgpt 0.1.2
@beforewave/agent-helm       0.1.2
```

Other upstream tools have tested baseline versions documented in `INSTALL_WINDOWS.md`. Newer versions may work, but should be validated before changing the reference baseline.

## `dsh`, `serena`, or `tunnel-client` is not found

Confirm the required executable is on `PATH` in the same PowerShell session:

```powershell
Get-Command dsh
Get-Command serena
Get-Command tunnel-client
```

The repository deliberately does not silently install system-level executables.

## The status script cannot be found

Run commands from the repository root, or use the full script path.

For example:

```powershell
Set-Location C:\Path\To\academic-research-hub
.\scripts\Status-AcademicResearchHub.ps1
```

The example path is a placeholder; do not copy a private machine path into issues or documentation.

## Proxy troubleshooting

Proxy use is optional and disabled by default.

If your environment requires an HTTPS proxy, configure the local ignored file:

```text
config\hub.config.local.psd1
```

with:

```powershell
Proxy = @{
    Enabled = $true
    Url     = 'http://127.0.0.1:PORT'
}
```

Do not hardcode personal proxy settings into public source files.

## Safe recovery sequence

For a verified degraded runtime:

```powershell
.\scripts\Status-AcademicResearchHub.ps1
.\scripts\Stop-AcademicResearchHub.ps1
.\scripts\Start-AcademicResearchHub.ps1
.\scripts\Status-AcademicResearchHub.ps1
```

Never use a blanket `Stop-Process node -Force` or terminate unknown listeners merely because they occupy one of the default ports.

## Reporting a problem

Before opening a public issue, remove or redact:

- Runtime API keys;
- Tunnel IDs;
- local usernames and absolute paths;
- private workspace names;
- connector or organization identifiers;
- logs containing control-plane identifiers.

Include the Hub state, component names, software versions, and sanitized error text instead.
