# Testing and release gates

The project uses layered gates so a passing local port check is not confused with an end-to-end OpenAI connection.

## Static public-safety gate

Run:

```powershell
.\scripts\Test-AcademicResearchHub.ps1
```

The test checks required public files, PowerShell parsing, `.gitignore` coverage, placeholder configuration, integration version pins, local patch wiring, and common secret/private-path patterns.

Current Phase 4 baseline:

```text
PASS: 43 static/public-safety checks passed.
```

## Isolated clean-profile installation

The dependency installer has been tested with a new temporary `DSH_HOME`, with no pre-existing user Web profile.

The clean-profile test verified that:

- the Web profile can be initialized from zero;
- pnpm build approval is limited to `@beforewave/dsh-with-chatgpt`;
- `@beforewave/dsh-with-chatgpt@0.1.2` installs successfully;
- `@beforewave/agent-helm@0.1.2` is present;
- the upstream default `daemonSocket` is empty;
- the repository-generated Windows overlay changes it to a named pipe without copying a user's private profile.

## Local-runtime E2E

Run:

```powershell
.\tests\Invoke-LocalRuntimeE2E.ps1
```

This test deliberately disables Secure MCP Tunnel and uses only temporary resources:

```text
DSH Web      47080
Agent Helm   47081
Tunnel test  47082 (must remain closed)
DSH_HOME     temporary directory
named pipe   unique per test
```

Expected milestones:

```text
LOCAL_RUNTIME_START_PASS
STATUS_DEGRADED_PASS
STOP_CLEANUP_PASS
LOCAL_RUNTIME_E2E_PASS
```

`DEGRADED` is the correct status because the tunnel is intentionally disabled. The test then verifies that the public stop script terminates only verified test processes and releases all test ports.

## Real-runtime observation

The public status script has also been run read-only against a working three-component Secure MCP Tunnel deployment. It correctly classified that runtime as `HEALTHY` only when:

- DSH Web, Agent Helm, and `tunnel-client` were all verified;
- `/readyz` succeeded;
- `commands_poll_last_successful_timestamp_seconds` was greater than zero.

No secrets are stored in this document.

## Gate not yet automated

A destructive handover test in which the public `Start-AcademicResearchHub.ps1` replaces an already-running production/private tunnel is intentionally not automated. Stopping that tunnel can sever the control channel used to perform the test.

Before declaring a deployment production-ready, perform a controlled manual start test in an environment where losing the active tunnel does not strand the operator, or use a separate test Tunnel ID/workspace.
