# Changelog

All notable changes to Academic Research Hub are documented here.

## [Unreleased]

### Added

- Structured bug and feature-request issue forms with explicit secret-redaction requirements.
- Pull request template with validation, compatibility, and security/privacy checklists.
- Support guidance, project Code of Conduct, and repeatable release checklist.
- GitHub Actions YAML parsing with pinned PyYAML validation for repository metadata.
- Isolated E2E harness hard-refuses reference deployment ports and uses the production `dsh` adapter ID contract.
- Monthly Dependabot updates for GitHub Actions.
- Migration/engineering story documenting the Windows socket, health-gate, DPAPI, and clean-profile lessons.


## [0.1.0] - 2026-08-26

First public pre-release of the Windows reference implementation.

### Added

- Public-safe PowerShell lifecycle scripts for initialize, start, status, stop, dependency checks, and static safety checks.
- Windows DPAPI storage for the Runtime API Key outside the repository.
- Local ignored configuration for Tunnel ID, optional proxy settings, ports, and timeouts.
- Reproducible DSH Web integration using `@beforewave/dsh-with-chatgpt@0.1.2` and `@beforewave/agent-helm@0.1.2`.
- Minimal pnpm build approval for the pinned DSH integration package.
- Windows named-pipe overlay for Agent Helm via DSH `--patch`.
- Runtime state classification: `STOPPED`, `STARTING`, `DEGRADED`, and `HEALTHY`.
- Process-ownership checks that refuse to terminate unverified listeners.
- Control-plane health validation using both `/readyz` and `commands_poll_last_successful_timestamp_seconds > 0`.
- Isolated local-runtime E2E harness using a temporary clean `DSH_HOME`.
- GitHub Actions static/public-safety CI on `windows-latest`.
- Architecture, installation, security, testing, third-party, and troubleshooting documentation.

### Validation evidence

- Fresh DSH profile installation from an empty temporary `DSH_HOME`: PASS.
- Windows named-pipe composition through generated DSH overlay: PASS.
- Isolated DSH Web + Agent Helm launch/status/stop E2E: PASS.
- Read-only observation against a real three-component Secure MCP Tunnel runtime: `HEALTHY`.
- Post-commit Git-history secret scan: PASS.
- Public fresh clone from GitHub matched local HEAD and passed the repository static-safety gate.
- GitHub Actions CI on the release-candidate commit: PASS.

### Known limitation

The destructive full handover in which the public `Start-AcademicResearchHub.ps1` replaces the operator's only active real Secure MCP Tunnel has not been automated or executed in this release workflow. Doing so can sever the control channel used to perform the test.

`v0.1.0` should therefore be treated as a pre-release Windows reference implementation, not a production support guarantee. A separate test Tunnel or an operator-safe manual environment is recommended before declaring a deployment production-ready.
