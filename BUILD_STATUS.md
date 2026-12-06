# Local installer candidate — 2026-12-06

Installer version: 0.2.0. Embedded server/runtime: 0.5.17.
Private source commit: `68c6cd15c7f22db9d5641024229212ae6681ce4e`.
Archive SHA256: `c23480031372c7c9ab9917d70800eba1827286f52e306d3bd7078e075c9cbe60`.
Payload manifest SHA256: `8c6bc1f0a1b784a6b8ef3263ffa8e8fecea93290ceb81e842617e6b13d642c7b`. Payload schema 2; exact 29-file allowlist.
Architecture: universal arm64+x86_64; macOS >=13.0.

Source tests: 261 PASS, 3 skipped; final storage-environment/upgrade subset: 25 PASS.
GUI Foundation progress test: PASS (18 gates, false success, malformed JSON).
Actual ZIP inspection: PASS (exact shared allowlist, SHA, source parity and version).
Live runtime: official --plan/upgrade, healthz/readyz, initialize, remote tools/list
(39 tools), schemas and challenge probe PASS after Actions refresh. Remote read-only
run_start/run_wait/run_result PASS; run_cancel verified on a separate owned test run.
Existing history preserved across service restarts. Fixture upgrade/rollback,
interruption, repeat invocation and active/waiting guards PASS.

No clean macOS VM available: fixture/mock and clean local payload-root checks do not
prove a clean Mac installation. Follow the private source clean-mac-checklist.md.
Candidate is unsigned/unnotarized and NOT released/distributed. ZIP is Git-ignored;
private Executor code/state/credentials are not pushed to this public source repo.
No repository visibility change, package publication or GitHub release performed.

Workspace setup completion remains gated on explicit operator selection/confirmation;
real tunnel transport and remote schemas have independently passed. Native alias
inventory may retain stopped-manager metadata; the LaunchAgent is the verified owner.
