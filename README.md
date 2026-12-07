# Codex Executor Installer

This public repository contains the source of a local macOS setup application.
It is **not** the Codex Executor runtime source. The runtime payload is supplied
from a separate private checkout when building a release. The resulting app
contains Python runtime source files and must be treated as inspectable by
recipients, even though the source Git repository stays private.

The app guides a user through Homebrew dependencies, a separate OpenAI tunnel,
secure runtime-key storage in macOS Keychain, service setup and local health
checks. macOS file permissions and account sign-in always require the user's
own action. It does not bypass Gatekeeper or grant Full Disk Access itself.

Build from the canonical private source with:

```sh
./scripts/build.sh /absolute/path/to/private/codex-executor
```

The only release candidate is `dist/Codex Executor Installer.zip` in this
repository. A local, unsigned build is **not** ready for distribution. Before
publishing, sign with a Developer ID Application certificate, notarize the
archive, test on a clean second Mac, and review the embedded payload.

The app never creates a tunnel automatically: the user creates one in OpenAI
Platform, pastes its ID and runtime key, then connects it in ChatGPT. See the
[official Secure MCP Tunnel guide](https://developers.openai.com/api/docs/guides/secure-mcp-tunnels).

## Проверяемая установка 0.2.0

Shared payload contract: private source install/payload.py (server 0.5.17). Build embeds exact allowlist, modes, SHA and source commit in release.json, including runtime_owner/gate, HTTP transport and cycle engine. Universal arm64+x86_64 macOS 13 candidate; final ZIP is ignored by Git and never uploaded by build. Build staging/cache are local under ~/.codex/applications/codex-executor-installer-runtime_part.

GUI shows all 18 checks and never infers workspace connection from a local health check. Setup needs real tunnel initialize/tools/list/challenge echo plus explicit operator workspace confirmation. Pending setup exits 2; only verified setup exits 0. Existing installation uses --plan then guarded upgrade with backup/rollback; waiting runs block updates. See the private source docs/install-macos.md and docs/clean-mac-checklist.md for operational details. No clean macOS VM was available on 2026-12-06; fixtures/local clean-root checks do not confirm a clean Mac. Candidate remains unsigned/unnotarized and is not released.

### Executor execution policy

Installer 0.2.1 embeds MCP runtime 0.5.19. The local installation owns the Codex CLI sandbox default: `danger-full-access`. ChatGPT Chat/Work permissions are not inherited. The portable installer exposes `--default-sandbox`; upgrades preserve an existing explicit setting. Normal MCP runs omit `sandbox`, and explicit user-requested restrictions remain honored. This does not grant root, macOS Privacy permissions, or consent for external side effects. Worker/cycle confirmation gates remain separate.

### Checkpoint reply policy (0.2.2 / runtime 0.5.20)

An existing installation can opt in with official `upgrade --answer-policy controller-relay --plan`, then the same command without `--plan`. This trusts the controlling ChatGPT agent to relay explicit user replies; it does not independently authenticate human origin. `verified-host` remains closed without a trusted host channel. The selected mode is saved, preserved across ordinary upgrades, and rolled back with the installation backup. Reply validation binds current checkpoints/actions and exact retry receipts. Full access alone never consumes a checkpoint.
