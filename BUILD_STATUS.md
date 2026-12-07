# Local installer candidate — 2026-12-06

Installer version: 0.2.1. Embedded server/runtime: 0.5.19.
Private source commit: `2347fbbb71a0bf82b5651a8cdbe5f61b6ebd661d`.
Archive SHA256: `b67a1ecf24f5cf0e7b1c7a9bc2fc30d9318275cb498ba3a48df8a8252ac894ad`.
Payload manifest SHA256: `d1723f739f28c040a9d52b2f2ef855b621a38f814af7cbd51dd333ae18eb12ab`.
Universal arm64+x86_64, macOS >=13. Payload schema 2, 29 exact allowlisted files.

Source suite: 265 PASS, 3 skips. Includes policy resolution, idempotency, actual CLI command construction, installer migration/upgrade/rollback and interruption coverage. ZIP allowlist/SHA/source/version parity: PASS. Swift 18-step success-gate regression: PASS.
Runtime upgraded through independent official --plan/upgrade with checksummed rollback backup. Local healthz/readyz/initialize/tools/list/probe PASS. Source/runtime payload parity PASS. Installation default_sandbox=danger-full-access. Tunnel/Keychain/LaunchAgent identities unchanged; the existing paused Project Init cycle is byte-for-byte unchanged. Remote challenge probe and status PASS after an initial post-restart timeout. After user Refresh, a tools/list call completed in the MCP method audit; the strict setup receipt still does not record it, so installation verification remains incomplete. Real connected-MCP run_start without sandbox passed: run 2f347a36-2a6c-45dd-9ec0-a1254d1161b2, plus its nested safe execution 5f2c787e-c45d-46d7-b641-5bba207d8c62; both actual Codex turn_context sandbox policies are danger-full-access. The probe file outside source cwd matches exact expected bytes and SHA256 c20f47275ee31270adda17e86f4224876a841de2c4cc5d32a01b1271d95bd257. Both runs completed at attempt 1. No claim of all 18 setup gates passing.

The local installation owns CLI execution access independently of ChatGPT Chat/Work mode. Normal MCP run_start omits sandbox; explicit user-requested restrictions remain honored. Existing runs keep their saved mode. This change does not implement a trusted worker/cycle consent channel or resume existing approval checkpoints.

Candidate remains unsigned/unnotarized; no clean macOS VM test or release. Archive is Git-ignored. Public repository contains installer source/provenance only, not private payload/state/credentials. No package/release publication or repository visibility changes.
