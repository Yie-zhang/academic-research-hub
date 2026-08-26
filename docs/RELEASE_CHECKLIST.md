# Release Checklist

Use this checklist for every public tag or GitHub Release.

## 1. Source and security freeze

- [ ] Working tree is clean or all intended changes are staged.
- [ ] `scripts/Test-AcademicResearchHub.ps1` passes.
- [ ] `git diff --check` passes.
- [ ] Staged/history scan finds no real Tunnel ID, API key, DPAPI blob, user-specific Windows path, private workspace identifier, or sensitive runtime metadata.

## 2. Runtime validation

- [ ] Dependency check passes for the documented baseline.
- [ ] Clean-profile DSH installation succeeds.
- [ ] Windows named-pipe overlay composes correctly.
- [ ] Isolated local-runtime E2E passes on dedicated test ports.
- [ ] Real Secure MCP Tunnel health is observed read-only when available.
- [ ] Any destructive full handover test is performed only in an operator-safe test environment.

## 3. Documentation

- [ ] README status and test counts match the current code.
- [ ] CHANGELOG entry is complete.
- [ ] INSTALL, TESTING, TROUBLESHOOTING, SECURITY, and third-party notes are current.
- [ ] Markdown relative links resolve.

## 4. GitHub checks

- [ ] Push target commit to `main`.
- [ ] GitHub Actions CI succeeds on the exact release commit.
- [ ] Fresh public clone HEAD equals local HEAD.
- [ ] Fresh public clone passes static/public-safety tests and independent secret scan.

## 5. Tag and release

- [ ] Create an annotated semantic-version tag.
- [ ] Verify remote tag dereferences to the intended commit.
- [ ] Publish GitHub Release with accurate production/pre-release status.
- [ ] Re-audit the public Release object after publication.

## 6. Post-release

- [ ] Confirm repository About/Topics and support links remain accurate.
- [ ] Triage release-related issues.
- [ ] Record regressions and follow-up work in issues/milestones rather than silently editing release claims.
