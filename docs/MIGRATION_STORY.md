# Migration Story: Building a Reliable Windows Local-Agent Bridge

Academic Research Hub grew out of a practical requirement: let ChatGPT reason over real local research and code workspaces without turning those workspaces into public artifacts or relying on manual copy/paste.

The current design is not the first architecture that was tried. Earlier experiments used a heavier local-bridging stack built around containerized MCP services, private networking, and dynamic authentication. That approach demonstrated the basic workflow, but it also created multiple failure domains on Windows: container lifecycle, local networking, authentication state, and process ownership all had to remain aligned.

The project was therefore rebuilt around OpenAI Secure MCP Tunnel and a smaller local capability layer.

## Final architecture

```text
ChatGPT
   |
OpenAI Secure MCP Tunnel
   |
tunnel-client
   |
Agent Helm
   +-- Serena
   +-- DeepSeek Harness (DSH)
```

The design separates four concerns:

1. **Remote-to-local transport** is handled by OpenAI Secure MCP Tunnel.
2. **Local capability routing** is handled by Agent Helm.
3. **Code intelligence** is provided by Serena.
4. **Longer native coding-agent execution** can be delegated to DSH.

The repository focuses on the Windows orchestration and safety layer around those upstream components.

## Windows failure mode: Unix-style daemon sockets

The tested `@beforewave/dsh-with-chatgpt@0.1.2` integration composes Agent Helm automatically, but its default `daemonSocket` is empty. On the tested Windows deployment, the Agent Helm daemon could not reliably use the Unix-style socket path normally associated with:

```text
~/.agent-helm/run/daemon.sock
```

The failure surfaced as a Windows `listen EACCES` error.

The working compatibility boundary is a Windows named pipe:

```text
\\.\pipe\agent-helm-daemon
```

Academic Research Hub does not patch upstream source code and does not copy a private DSH profile. Instead, it generates a minimal local DSH overlay and passes it with `--patch`. That keeps the workaround reproducible and removable.

## A readiness endpoint is not end-to-end health

One of the most important operational findings was that:

```text
/readyz = 200
```

is necessary but not sufficient.

It proves that the local tunnel process is responding. It does not prove that the tunnel has successfully polled the OpenAI control plane.

Academic Research Hub therefore treats the following metric as a separate health gate:

```text
commands_poll_last_successful_timestamp_seconds
```

A runtime is classified as `HEALTHY` only when:

- DSH Web is listening and process ownership is verified;
- Agent Helm is listening and process ownership is verified;
- `tunnel-client` is listening and process ownership is verified;
- `/readyz` succeeds; and
- `commands_poll_last_successful_timestamp_seconds > 0`.

This distinction prevents a locally responsive but remotely disconnected tunnel from being reported as healthy.

## Partial-runtime recovery

A real failure mode during development was a standalone DSH Web process continuing to occupy its port while Agent Helm and Secure Tunnel were stopped.

A simple port check would report only that a port was occupied. That is not enough for safe automation.

The public runtime therefore distinguishes:

- `STOPPED`
- `STARTING`
- `DEGRADED`
- `HEALTHY`

and records the owning PID/process for configured listeners. Unknown listeners are never terminated automatically.

## Proxy behavior is configuration, not architecture

Some environments require an outbound HTTP(S) proxy for the tunnel client. The private development environment used one during diagnosis, but the public project intentionally does not hard-code a proxy product, address, or port.

Proxy routing is:

- disabled by default;
- explicitly configured in the ignored local config; and
- injected only for the runtime that needs it.

This makes the reference implementation portable to direct-connect environments.

## Credential boundary

The public repository never contains the Runtime API Key.

By default it is stored outside the repository at:

```text
%LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
```

The initializer reads the secret as a `SecureString` and persists the encrypted representation with Windows DPAPI. The start workflow decrypts it only for runtime startup, zeroes the temporary BSTR buffer, and removes credential-related environment variables in `finally`.

The Tunnel ID is also local configuration and is ignored by Git.

## Reproducibility lessons

A second important clean-environment finding involved pnpm.

A fresh DSH Web profile initially rejected the integration package postinstall step under pnpm's build-script safety policy. The reproducible bootstrap therefore adds only the minimum package approval needed for the pinned integration:

```yaml
allowBuilds:
  '@beforewave/dsh-with-chatgpt': true
```

It does not approve unrelated packages or reproduce machine-specific plugins.

The clean-profile acceptance path now verifies:

1. fresh temporary `DSH_HOME`;
2. pinned DSH integration installation;
3. Agent Helm transitive installation;
4. Windows named-pipe overlay composition;
5. isolated DSH Web + Agent Helm startup on dedicated test ports;
6. expected `DEGRADED` state with Secure Tunnel intentionally disabled;
7. verified-process shutdown; and
8. complete temporary-state cleanup.

## Why this is a reference implementation

The project is deliberately small. Its value is not a new tunnel protocol or a replacement for DSH, Serena, or Agent Helm.

The reusable engineering contribution is the Windows integration layer:

- public/private configuration separation;
- reproducible profile composition;
- DPAPI-backed local credential handling;
- process-ownership-aware lifecycle control;
- local-vs-control-plane health semantics;
- clean-profile bootstrap and acceptance tests; and
- auditable release gates.

## Known limitation

The public test suite does not automatically replace the operator's only active real Secure MCP Tunnel with the public start workflow. Doing so can sever the same control channel used to supervise the test.

That destructive handover should be validated with a separate test Tunnel or another operator-safe environment before a deployment is treated as production-ready.

## General lessons

The migration produced several principles that apply beyond this project:

1. A green local health endpoint is not automatically proof of end-to-end connectivity.
2. Cross-platform agent runtimes need explicit OS-native process and IPC boundaries.
3. Private development configuration should not become public installation requirements.
4. A safe stop command must verify ownership, not infer ownership from a port number.
5. Reproducibility requires testing from a clean profile, not only from the maintainer's working machine.
6. Release claims should be tied to explicit tests and known limitations rather than inferred from a successful local demo.
