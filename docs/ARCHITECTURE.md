# Architecture

## Data/control path

```text
ChatGPT
   |
OpenAI Secure MCP Tunnel
   |
tunnel-client
   |
Agent Helm
   +-- Serena
   +-- DSH native sessions
```

The tested local control ports are:

- `3080`: DSH Web
- `3457`: Agent Helm MCP/runtime
- `3458`: Secure Tunnel health, metrics, and local admin UI

The ports are configurable through `config\hub.config.local.psd1`.

## DSH composition

The Agent Helm / ChatGPT bridge is provided by the public DSH package:

```text
@beforewave/dsh-with-chatgpt@0.1.2
└── @beforewave/agent-helm@0.1.2
```

Academic Research Hub does not copy a user's full DSH Web profile. The repository generates a minimal Windows overlay at runtime and supplies it with DSH's `--patch` mechanism.

The overlay is responsible for:

- setting the Agent Helm daemon socket to the Windows named pipe `\\.\pipe\agent-helm-daemon`;
- setting the configured Agent Helm port;
- keeping tunnel environment-variable names aligned with the integration package;
- setting the configured tunnel health/metrics listener.

Private extensions such as UI skins, Chrome DevTools MCP, Stata MCP, model routers, or local plugin source links are outside the reference architecture.

## Startup path

1. Load local config.
2. Validate required executables and pinned DSH integration package versions.
3. Validate the external DPAPI secret file.
4. Refuse startup when configured ports are partially occupied or owned by unverified processes.
5. Generate the local Windows DSH overlay.
6. Decrypt the Runtime API Key in memory.
7. Set the control-plane environment variables for child startup.
8. Run DSH Web with the generated `--patch`.
9. Wait for the three local listeners.
10. Wait for `/readyz`.
11. Wait for `commands_poll_last_successful_timestamp_seconds > 0`.
12. Clear secret-bearing environment variables in `finally`.

## Health model

`/readyz` is a local readiness signal. It does not prove that the OpenAI control plane has successfully polled the tunnel.

The state machine therefore requires a positive control-plane poll timestamp before reporting `HEALTHY`.

## Process-safety model

Status and stop operations inspect the owning process for each configured port. Unknown or unverified owners cause a `DEGRADED` / safety-stop condition rather than automatic termination.
