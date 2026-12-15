# Local installer candidate

Installer 0.3.0 embeds Codex Executor 1.0.0-dev, payload schema 4.
The archive supports macOS on Apple Silicon and Intel.

- Source revision `447e32af16429ddfbe7de760ac02af157f41a2ce`
- Equivalent Executor tree in the private verification branch `d348ccba55fb6c4c1d9331f422e480f5e6b625ff`
- Archive SHA-256 `7e8d78977b528559c130d4257b71f22710d40589f719ff3b8b923918e2b897cb`
- Payload contract SHA-256 `39e4a59b04fe34b2283837d27ee5a302c09b67d0e51e120fdf277ce265c1a4ca`

Verified the archive allowlist, every payload hash, provenance, and both Mach-O
architectures. The extracted package produced a fresh-install plan in a temporary
home. The package also updated the existing v1 service and preserved its tunnel.
The new service passed local MCP readiness and matched the packaged manifest. The
rollback plan accepted the verified backup of the previous installation.

The archive is an unsigned, unnotarized local candidate. A separate clean Mac
installation and a public binary release require separate verification.

---

# Local installer candidate — stage 3, 2026-12-07

Installer 0.2.2, Executor 0.5.20,
payload schema 3, universal arm64/x86_64.
Private source commit `a2d559925e85c358d6bb0941e5e25a4cfb03a9eb`.
Archive SHA-256 `be534638d9a3e5f7efda1110ae526b5cbf59244833c246163ff8d69aea929352`.
Payload contract SHA-256 `7fd72814de69082d5e3443d14381e4b84b691cad90cc7d48a983b385ca72a2af`.

Includes the resolver and lock for the private v0.0.18-stage2 source
package. Verified clean-directory private download and offline cache
reuse on macOS arm64. Portable installer tests passed, including simulated
LaunchAgent rollback. The native candidate is local and unsigned. New
GUI installation on a separate clean Mac and hosted stage2 activation
remain pending. The live Executor continues serving its existing pin.

---

# Local installer candidate — 2026-12-06

Installer 0.2.2, runtime/server 0.5.20. Private source commit `8f6c56c15b0cbe6d7adda5996d6a042822dd0802`.
Archive SHA256: `f6cca398fadb89968537c0f26908369d3e221b89b61cad0b967a5abecb0abcb3`.
Payload manifest SHA256: `8b8c3a6ae3f92431816f0565c246b18846c632842d23eaa30ea955ce16e4f0d7`. Universal arm64+x86_64, macOS >=13, payload schema 2 / 29 files.

Source tests: 278 PASS, 3 skipped; final worker/documentation adjustment: 51 targeted PASS. New reply tests cover checkpoint/action binding, concurrent exact retry, conflicting/stale input, text/images, retained sandbox, missing CLI identity rejection, saved state recovery, UI policy selection and upgrade/rollback policy preservation. ZIP allowlist/SHA/source parity and Swift 18-step success-gate tests PASS.

Runtime installed through independent official --plan/upgrade with backup/rollback. Source/runtime parity PASS. Local healthz/readyz/initialize/tools/list/probe PASS. Selected policy controller-relay; default execution sandbox danger-full-access preserved. Tunnel/Keychain/LaunchAgent/state identity preserved.

Live remote original cycle (recorded locally) resumed with the previously explicit user reply through cycle_answer; status active, stage/generation 5. Reviews, counters, checkpoint and last run unchanged. Exact remote retry returned duplicate=true; one reply receipt, no new run.
Real CLI test through local MCP socket: run (recorded locally) asked a question, accepted the user's selected channel text, resumed the same run/thread and completed at attempt 2. Exact retry did not dispatch twice; one receipt. This does not prove rendering/answer routing from an ordinary ChatGPT widget.

Limitations: fresh model-visible reply tool discovery in ChatGPT requires Refresh tools; the strict installer remote tools_list receipt remains incomplete, so no all-18-gates installation claim. Controller relay trusts the controlling agent and explicitly does not attest independent human origin or protect against a hostile same-UID full-access worker. Verified-host mode remains fail-closed without such a channel. Existing project/author approvals and external-action consent still apply.

Unsigned/unnotarized local candidate. No clean Mac/VM verification, package upload, release publication or visibility changes. dist archive is ignored and not pushed. Public repository contains installer source/provenance only.
