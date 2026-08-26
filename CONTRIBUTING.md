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
