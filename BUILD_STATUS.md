# Local installer candidate — 2026-12-06

Installer version: 0.2.0 (GUI unchanged). Embedded server/runtime: 0.5.18.
Private source commit: `7e9bb62454e959cbf3f3951a19df4ed2da3c9b3c`.
Archive SHA256: `f3634f7cff131b34695fd0ddafee6a880d3aa3ab1b7eb53dcf0ea8025a1bd6d6`.
Payload manifest SHA256: `82aa41d28cbc1aca760bf5600ed06f245beacb9d8aac46a7c9375c95588969da`.
Universal arm64+x86_64, macOS >=13. Payload schema 2, 29 exact allowlisted files.

Source suite: 261 PASS, 3 skips. Targeted wait/routing tests: 36 PASS.
Native tunnel-client HTTP long-wait regression: PASS, 65.41 seconds; 60000 ms timeout
then the SAME run completes at attempt 1, with responsive concurrent card reads.
ZIP allowlist/SHA/source/version parity: PASS. Runtime installed through independent
official --plan/upgrade with backup; local healthz/readyz/initialize/tools/list/probe PASS.
Existing Project Init cycle state preserved byte-for-byte. Remote challenge probe PASS;
fresh remote tools/list/schema and ChatGPT Project Instructions await user Refresh/save.
The wait protocol is now first in MCP initialize; each run_wait reply supplies an explicit
continuation/review/checkpoint instruction. Existing assignment recovery does not create a new run.

Cloud ChatGPT project settings were not edited: connector has no such method and Computer
Use refused com.openai.codex. Ready-to-paste instructions are stored in canonical private docs.
No claim is made that a real target ChatGPT model has completed a long-wait trial after this update.

Candidate remains unsigned/unnotarized; no clean macOS VM test or release. Archive is Git-ignored.
Public repository contains installer source/provenance only, not private payload/state/credentials.
No package/release publication or repository visibility changes.
