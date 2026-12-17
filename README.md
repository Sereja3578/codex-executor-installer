# Codex Executor installer for macOS

This repository holds the Swift installer. The canonical Executor source is in
the separate private source repository. The installer embeds the v1 payload
from that source and runs its existing guarded transactions.

Build a local candidate with:

```sh
./scripts/build.sh /absolute/path/to/private/codex-executor
python3 -B tests/test_payload.py /absolute/path/to/private/codex-executor
```

The build is universal for Apple Silicon and Intel, with macOS 13 or later.
The archive is `dist/Codex Executor Installer.zip`. It contains a versioned
payload manifest and the source commit. Temporary build files stay in the
registered installer runtime. [Local build record](BUILD_STATUS.md).

An approved Chrome Web Store extension ID can be pinned in a build with
`./scripts/build.sh /absolute/path/to/private/codex-executor --chrome-store-id <id>`.
Leave it unset for a development candidate. A candidate with no Store ID
does not claim the extension is published.

## Install or update

- For a new installation, check the prerequisites, enter your own tunnel ID,
  save its runtime key in Keychain, and choose an existing workspace. To run
  tasks, supply the reviewed operator policy. Without a policy the service
  can verify its connection and retains the execution gate.
- For an existing 0.5 installation, select the workspace and use the migration
  action. It reuses the tunnel and archives the previous installation.
  Active or resumable work blocks migration.
- For an existing v1 installation, use **Update v1**. The operation preserves
  your tasks, tunnel and settings. To restore an installation, select the
  corresponding transaction in the registered Executor backups. The
  installer checks the transaction before making changes.
- Verify the local MCP and tunnel health. Refresh the tools in the ChatGPT
  connection and call `executor_status` in the intended chat. For Codex CLI,
  use the installer’s dedicated profile action and verify with
  `codex -p codex-executor mcp list`.

## Optional Chrome connection

After installing or updating Executor, open **Use my Chrome**. Select the
Chrome profile you want to use before opening the Store link. For a local
pilot, choose the unpacked option, load the bundled folder in Chrome and
enter its extension ID. Chrome handles confirmation. Enable the local bridge,
then generate a pairing code and enter it in the extension. The app offers
connection checks, grant revocation and disabling the separate broker. To
switch builds, revoke the profile, disable Chrome, choose **Reset registration**
and then connect and pair the new build.
Enabling Chrome does not restart the Executor tunnel. Verify the worker
from ChatGPT after checking the bridge in the installer.

The local unsigned archive requires Developer ID signing, notarization and
verification on a separate clean Mac before distribution. Do not publish
the bundled private payload without the owner’s authorization.

## Optional Safari connection

In a build with the signed Safari companion, open **Use my Safari** and
install the companion. Launch it from the installer, then enable the
extension in Safari Settings for the chosen profile and grant website
access. Enable the local connection, request the pairing code and enter it
in the extension popup. Check the connection before running a worker test.
The owner completes password, sign-in and verification prompts in Safari.

To include a prepared, signed companion in a local installer build, pass
`--safari-companion /path/to/ExecutorSafari.app --safari-team-id TEAM_ID`
to `scripts/build.py`. The build verifies the companion, extension, and
both nested helpers before and after copying them. Builds without the
companion show the Safari section with setup unavailable.

## Allow schedules from ChatGPT

After completing Executor setup with the verified account quota, open
**Расписания из ChatGPT**. Set the maximum weekly-quota share for one
scheduled task and the planning horizon, then confirm. Refresh the tools
in the existing ChatGPT connection. The chat can now prepare a schedule
and request one approval for its goal, timing and quota before it sets up
the scheduler.

Changing these limits or disabling enrollment invalidates grants created
from chat. Existing schedules provisioned in the operator file keep their
own grants. Model preferences and the Executor connection are preserved.
