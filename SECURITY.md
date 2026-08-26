# Security Policy

## Never commit

Do not commit or paste into issues or pull requests:

- Runtime API keys or other API credentials
- Real OpenAI Secure MCP Tunnel IDs
- DPAPI blobs, token files, or `.env` secrets
- Private research paths or workspace identifiers
- Runtime logs containing request or account metadata

The default Runtime API key file is outside the repository:

```text
%LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
```

`Initialize-AcademicResearchHub.ps1` reads the key as a `SecureString` and persists the encrypted representation with Windows DPAPI. `Start-AcademicResearchHub.ps1` decrypts it only in memory, zeroes the BSTR buffer, and removes `CONTROL_PLANE_API_KEY` and `CONTROL_PLANE_TUNNEL_ID` in `finally`.

The stop workflow verifies process identity and refuses to terminate unknown listeners.

`/readyz` alone is not considered end-to-end health. `HEALTHY` additionally requires `commands_poll_last_successful_timestamp_seconds > 0`.

See [docs/SECURITY_MODEL.md](docs/SECURITY_MODEL.md).

## Vulnerability reports

Do not publish exploitable security details or credentials in a public issue. Until a dedicated private reporting channel exists, open only a minimal issue requesting private maintainer contact.
