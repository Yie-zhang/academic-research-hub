# Windows installation and reproducibility

Academic Research Hub separates upstream runtimes from the repository's own Windows orchestration.

## Tested baseline

| Component | Tested version |
| --- | --- |
| Node.js | 24.19.0 |
| DeepSeek Harness (DSH) | 0.1.1-rc.2 |
| Serena | 1.7.0 |
| OpenAI `tunnel-client` | 0.0.11 |
| `@beforewave/dsh-with-chatgpt` | 0.1.2 |
| `@beforewave/agent-helm` | 0.1.2 |

Node.js 22+ is required by the DSH integration package. DSH is in developer preview; the table records the validated baseline rather than promising compatibility with every future version.

## 1. Install upstream prerequisites

### Node.js

Install Node.js 22 or newer and confirm:

```powershell
node --version
```

### DeepSeek Harness

Follow the upstream DeepSeek Harness installation/quick-start instructions and ensure the `dsh` CLI is available to PowerShell:

```powershell
dsh --version
```

The upstream project also documents `npx @deepseek-ai/dsh web` as its quick-start path.

### Serena

Serena's upstream quick start currently uses `uv`:

```powershell
uv tool install -p 3.13 serena-agent
serena init
serena --version
```

Language-server dependencies may vary by the languages you want Serena to index.

### OpenAI Secure MCP Tunnel

ChatGPT does not connect directly to a local/private MCP server. OpenAI documents Secure MCP Tunnel as the mechanism for connecting a private, on-premises, or developer-machine MCP server without exposing it to the public internet.

Obtain Secure MCP Tunnel access, a Tunnel ID, an appropriately scoped Runtime API key, and `tunnel-client` through the channels available to your OpenAI account/workspace.

This repository does **not** download, redistribute, or create `tunnel-client`/Tunnel access.

Confirm the client is available:

```powershell
tunnel-client --version
```

## 2. Check/install the DSH integration

Run:

```powershell
.\scripts\Install-AcademicResearchHubDependencies.ps1 -CheckOnly
```

If the integration is missing, run:

```powershell
.\scripts\Install-AcademicResearchHubDependencies.ps1
```

The installer uses DSH's Web-profile plugin manager to install the tested integration:

```text
@beforewave/dsh-with-chatgpt@0.1.2
└── @beforewave/agent-helm@0.1.2
```

On a fresh DSH profile, pnpm may block package build scripts by default. The installer adds only the minimal approval required for:

```yaml
allowBuilds:
  '@beforewave/dsh-with-chatgpt': true
```

It does not approve unrelated package builds or install private profile extensions.

## 3. Initialize local config and secret storage

Run:

```powershell
.\scripts\Initialize-AcademicResearchHub.ps1
```

The initializer creates:

```text
config\hub.config.local.psd1
```

from the public example and stores the Runtime API key outside the repository using Windows DPAPI:

```text
%LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
```

The key is entered with `Read-Host -AsSecureString`; plaintext is never written to the repository.

## 4. Configure the Tunnel ID

Edit:

```text
config\hub.config.local.psd1
```

and replace:

```text
YOUR_TUNNEL_ID
```

with the Tunnel ID assigned to your environment.

Do not commit this local config.

## 5. Windows named-pipe overlay

The tested `@beforewave/dsh-with-chatgpt@0.1.2` composition has an empty `daemonSocket` by default. The Windows reference implementation generates an ignored local overlay with:

```yaml
daemonSocket: '\\.\pipe\agent-helm-daemon'
```

The overlay also synchronizes the configured Agent Helm and tunnel-health ports. DSH Web receives its configured port through `--port`.

The overlay is passed with DSH's `--patch` option; the repository does not rewrite the user's permanent `~\.dsh\profiles\web\cordis.patch.yml`.

## 6. Start and validate

```powershell
.\scripts\Start-AcademicResearchHub.ps1
.\scripts\Status-AcademicResearchHub.ps1
```

`HEALTHY` requires:

1. DSH Web, Agent Helm, and `tunnel-client` are all listening;
2. each listener matches the expected process identity;
3. tunnel `/readyz` succeeds;
4. `commands_poll_last_successful_timestamp_seconds > 0`.

If only some components are running, the state is `DEGRADED`; the start script will not silently kill or overwrite them.

## 7. Stop safely

Interactive:

```powershell
.\scripts\Stop-AcademicResearchHub.ps1
```

Non-interactive:

```powershell
.\scripts\Stop-AcademicResearchHub.ps1 -NoPrompt
```

Unknown/unverified listeners are a safety stop: the script refuses to terminate them.

## 8. Reproducibility tests

Static safety:

```powershell
.\scripts\Test-AcademicResearchHub.ps1
```

Isolated clean-profile local E2E:

```powershell
.\tests\Invoke-LocalRuntimeE2E.ps1
```

The local E2E uses temporary ports `47080/47081/47082`, a temporary `DSH_HOME`, and a unique named pipe. Secure Tunnel is deliberately disabled so the test never requires or sends an OpenAI credential.

See [TESTING.md](TESTING.md) for the release-gate evidence and the remaining manual full-tunnel handover limitation.
