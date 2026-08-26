# Security model

## Protected assets

The main sensitive values are:

- OpenAI Runtime API Key;
- Secure MCP Tunnel ID;
- local workspace contents;
- local DSH/Agent Helm session state and logs;
- machine-specific paths and identifiers.

## Repository boundary

No real Runtime API Key, Tunnel ID, DPAPI blob, private workspace identifier, username, or private research path belongs in Git.

The local config file and generated runtime directory are ignored by version control.

## Credential boundary

The Runtime API Key is stored by default at:

```text
%LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
```

`Initialize-AcademicResearchHub.ps1` reads it as a `SecureString` and persists the protected representation with Windows DPAPI.

`Start-AcademicResearchHub.ps1` decrypts the value only for child-process startup, puts the required variables into the process environment, and removes them in a `finally` block even when startup fails.

The Tunnel ID is kept in the ignored local config rather than source code.

## DSH profile boundary

The public implementation does not copy or rewrite a user's full DSH profile.

It relies on the public integration package `@beforewave/dsh-with-chatgpt@0.1.2` and creates a minimal generated overlay that contains only non-secret runtime settings. This prevents private UI plugins, MCP servers, local source links, and unrelated machine configuration from leaking into the reference implementation.

## Windows daemon transport

The tested Windows integration requires Agent Helm to use the named pipe:

```text
\\.\pipe\agent-helm-daemon
```

rather than a Unix-style daemon socket. The setting is injected through a generated DSH `--patch` overlay instead of editing the permanent DSH user profile.

## Local readiness versus control-plane health

A successful local `/readyz` response proves only that the tunnel process is locally ready.

`HEALTHY` additionally requires:

```text
commands_poll_last_successful_timestamp_seconds > 0
```

This protects against false-positive status when the tunnel process is listening locally but cannot reach or authenticate to the OpenAI control plane.

## Process ownership

Configured ports are not assumed to belong to the Hub merely because they are listening. The scripts inspect process identity and refuse unsafe termination when ownership cannot be verified.

## Proxy behavior

Proxy routing is opt-in. No proxy product or local port is hard-coded as a mandatory dependency.

## Remaining release risks

The public pre-release has completed clean-profile installation, isolated local-runtime E2E, MIT license selection, post-commit history scanning, public fresh-clone verification, and CI.

One destructive validation remains intentionally outside the automated release workflow: replacing the operator's only active real Secure MCP Tunnel with the public Start script. That handover can sever the control channel used to perform the test. Use a separate test Tunnel or an operator-safe manual environment before declaring a deployment production-ready.
