# Academic Research Hub

[![CI](https://github.com/Yie-zhang/academic-research-hub/actions/workflows/ci.yml/badge.svg)](https://github.com/Yie-zhang/academic-research-hub/actions/workflows/ci.yml)

> **Status: pre-release Windows reference implementation**

Academic Research Hub is a reproducible Windows orchestration layer for connecting ChatGPT to a local research/coding environment through **OpenAI Secure MCP Tunnel**, **Agent Helm**, **Serena**, and **DeepSeek Harness (DSH)**.

```text
ChatGPT
   |
OpenAI Secure MCP Tunnel
   |
tunnel-client
   |
Agent Helm
   +-- Serena
   +-- DSH / native coding-agent delegation
```

The project focuses on Windows-safe process orchestration, credential isolation, reproducible DSH composition, explicit runtime-state diagnostics, and auditable release gates.

## Why this repository exists

The upstream components already provide the core capabilities. This repository addresses the integration problems that appear when they are assembled into a persistent Windows workflow:

- Windows named-pipe compatibility for Agent Helm;
- DSH profile composition without copying a user's private profile;
- DPAPI-protected Runtime API key storage outside Git;
- optional proxy configuration rather than a hard-coded local proxy;
- safe process-ownership checks before termination;
- explicit `STOPPED`, `STARTING`, `DEGRADED`, and `HEALTHY` states;
- the distinction between local `/readyz` and successful OpenAI control-plane polling;
- clean-profile installation and isolated local-runtime E2E tests.

For the engineering history behind these decisions, see [docs/MIGRATION_STORY.md](docs/MIGRATION_STORY.md).

## Public / private boundary

The repository contains public lifecycle scripts, bootstrap logic, generated-profile logic, tests, architecture documentation, and non-secret examples.

It does **not** contain or redistribute:

- Runtime API keys or other OpenAI credentials;
- real Tunnel IDs;
- DPAPI blobs;
- private workspace IDs or research paths;
- usernames or machine-specific profile paths;
- private DSH UI skins, browser-debug integrations, statistical-software MCP servers, or model routers;
- OpenAI `tunnel-client`.

Local-only values are ignored by Git and the Runtime API key defaults to:

```text
%LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
```

## Tested baseline

| Component | Tested version |
| --- | --- |
| Node.js | 24.19.0 |
| DeepSeek Harness | 0.1.1-rc.2 |
| Serena | 1.7.0 |
| OpenAI `tunnel-client` | 0.0.11 |
| `@beforewave/dsh-with-chatgpt` | 0.1.2 |
| `@beforewave/agent-helm` | 0.1.2 |

DSH is currently a developer-preview project, so version changes may be breaking. The versions above are the tested baseline, not a claim that every newer version is incompatible.

## Prerequisites

Install the upstream runtimes first and make the commands available on `PATH`.

- **Node.js:** version 22 or newer.
- **DSH:** follow the DeepSeek Harness upstream installation/quick-start instructions.
- **Serena:** upstream currently recommends `uv tool install -p 3.13 serena-agent`, followed by `serena init`.
- **OpenAI Secure MCP Tunnel / `tunnel-client`:** obtain access and the client through OpenAI. The repository does not create or distribute this prerequisite.

See [docs/INSTALL_WINDOWS.md](docs/INSTALL_WINDOWS.md) and [THIRD_PARTY.md](THIRD_PARTY.md).

## Quick start

Check or install the pinned DSH integration:

```powershell
.\scripts\Install-AcademicResearchHubDependencies.ps1 -CheckOnly
.\scripts\Install-AcademicResearchHubDependencies.ps1
```

Initialize the local config and DPAPI-protected Runtime API key:

```powershell
.\scripts\Initialize-AcademicResearchHub.ps1
```

Edit:

```text
config\hub.config.local.psd1
```

and replace `YOUR_TUNNEL_ID`, then start and inspect:

```powershell
.\scripts\Start-AcademicResearchHub.ps1
.\scripts\Status-AcademicResearchHub.ps1
```

Stop only verified Hub processes:

```powershell
.\scripts\Stop-AcademicResearchHub.ps1
```

For automation:

```powershell
.\scripts\Stop-AcademicResearchHub.ps1 -NoPrompt
```

## Windows DSH composition

`@beforewave/dsh-with-chatgpt@0.1.2` provides the Agent Helm / Secure Tunnel integration. Academic Research Hub does not copy the user's permanent DSH Web profile.

Instead, it generates a local ignored overlay and passes it through DSH's `--patch` mechanism. On Windows the overlay supplies a named pipe:

```text
\\.\pipe\agent-helm-daemon
```

and synchronizes the configured DSH Web, Agent Helm, and tunnel health ports.

## Runtime states

- **STOPPED** 闁?no configured Hub component ports are listening.
- **STARTING** 闁?local components exist, but readiness/control-plane polling has not converged.
- **DEGRADED** 闁?only part of the stack is running or a configured port is owned by an unverified process.
- **HEALTHY** 闁?all components are verified, `/readyz` succeeds, and `commands_poll_last_successful_timestamp_seconds > 0`.

`/readyz` alone is intentionally not treated as proof of end-to-end connectivity.

## Testing

Static/public-safety gate:

```powershell
.\scripts\Test-AcademicResearchHub.ps1
```

Current baseline:

```text
PASS: 61 static/public-safety checks passed.
```

Isolated local-runtime E2E:

```powershell
.\tests\Invoke-LocalRuntimeE2E.ps1
```

This test creates a temporary clean `DSH_HOME`, installs the pinned integration, starts only DSH Web + Agent Helm on `47080/47081`, keeps Secure Tunnel intentionally disabled, verifies `DEGRADED`, safely stops the verified test processes, and removes all temporary state.

The public Status script has also been validated read-only against a real working three-component Secure MCP Tunnel runtime and correctly returned `HEALTHY`.

See [docs/TESTING.md](docs/TESTING.md) and [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Release status

Completed gates:

- public-source security separation;
- Windows PowerShell parser/static safety;
- fresh DSH profile installation;
- minimal pnpm build approval;
- Windows named-pipe composition;
- configurable DSH/Agent Helm/Tunnel ports;
- isolated local-runtime launch/status/stop E2E;
- read-only `HEALTHY` observation against a real Secure MCP Tunnel runtime;
- post-commit Git-history secret scanning;
- public fresh-clone verification from GitHub;
- MIT license and third-party dependency boundary.

Still intentionally not automated:

- a destructive handover where the public Start script replaces the operator's only active Secure MCP Tunnel;

A separate test Tunnel or an operator-safe manual environment should be used for the destructive full Start/Tunnel handover test.

Maintainer workflows are documented through issue/PR templates, [SUPPORT.md](SUPPORT.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), and [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).

## Repository layout

```text
.github/      CI workflow
config/       public configuration template
docs/         architecture, installation, security, testing, troubleshooting
examples/     non-secret DSH overlay example
scripts/      bootstrap and lifecycle scripts
tests/        isolated integration/E2E harness
```

## License

Academic Research Hub is released under the [MIT License](LICENSE).

See also [SECURITY.md](SECURITY.md), [SUPPORT.md](SUPPORT.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), [CONTRIBUTING.md](CONTRIBUTING.md), [THIRD_PARTY.md](THIRD_PARTY.md), and [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md).
