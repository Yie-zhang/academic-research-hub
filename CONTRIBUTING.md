# Contributing

Academic Research Hub is pre-release. Preserve these invariants:

1. No secrets or private machine identifiers in source control.
2. Never terminate an unverified process automatically.
3. Never equate local `/readyz` with successful OpenAI control-plane polling.

Run before submitting changes:

```powershell
.\scripts\Test-AcademicResearchHub.ps1
```

Keep real values in `config\hub.config.local.psd1` or external credential storage. Documentation and examples must use placeholders, not real Tunnel IDs, usernames, research paths, or credentials.

Pull requests should describe validation, compatibility, and security/privacy impact. Use the repository PR template. For runtime changes, run the isolated E2E harness when relevant. See [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) for release gates.
