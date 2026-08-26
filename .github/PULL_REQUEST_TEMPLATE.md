# Pull request

## What changed

Describe the scoped change and why it is needed.

## Validation

- [ ] `scripts/Test-AcademicResearchHub.ps1` passes.
- [ ] Relevant local/integration tests pass.
- [ ] Documentation is updated when behavior or setup changes.
- [ ] `git diff --check` is clean.

## Security / privacy checklist

- [ ] No API key, real Tunnel ID, DPAPI blob, token, private workspace ID, username-specific path, or sensitive runtime metadata is included.
- [ ] Unknown listeners are never terminated automatically.
- [ ] `/readyz` is not treated as proof of successful OpenAI control-plane polling.
- [ ] Any new local state is ignored by Git unless it is intentionally public.

## Compatibility

List tested Windows, PowerShell, DSH, Serena, tunnel-client, and integration versions when relevant.
