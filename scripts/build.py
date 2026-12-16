#!/usr/bin/env python3
"""Build a local candidate from the canonical private payload contract. No upload."""
import argparse
import hashlib
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def build(source, chrome_store_id=None, safari_companion=None, safari_team_id=None):
    if chrome_store_id is not None and re.fullmatch(r"[a-p]{32}", chrome_store_id) is None:
        raise ValueError("Expected a Chrome Web Store extension ID")
    if (safari_companion is None) != (safari_team_id is None):
        raise ValueError("A signed Safari companion and its signing team ID are both required")
    source = source.resolve()
    project = Path(__file__).resolve().parents[1]
    runtime = Path.home() / ".codex/applications/codex-executor-installer-runtime_part"
    for leaf in ("temp", "backups", "build"):
        folder = runtime / leaf
        if any(p.is_symlink() for p in (folder, *folder.parents)):
            raise ValueError("symlinked installer storage")
        folder.mkdir(parents=True, exist_ok=True)
    os.environ.update({key: str(runtime / "temp") for key in ("TMPDIR", "TMP", "TEMP")})
    sys.path.insert(0, str(source))
    from install import payload
    expected = payload.manifest(source, v1=True)
    dist = project / "dist"
    dist.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="candidate-", dir=runtime / "temp") as temp:
        stage = Path(temp)
        app = stage / "Codex Executor Installer.app"
        contents = app / "Contents"
        embedded = contents / "Resources/Executor"
        executable = contents / "MacOS/Codex Executor Installer"
        executable.parent.mkdir(parents=True)
        payload.copy(source, embedded, v1=True)
        swift_source = project / "Sources/Installer.swift"
        arch_bins = []
        for arch in ("arm64", "x86_64"):
            binary = stage / arch
            subprocess.run(["xcrun", "swiftc", "-parse-as-library", "-O", "-target", arch + "-apple-macos13.0",
                "-module-cache-path", str(runtime / "build/module-cache"), "-framework", "AppKit",
                "-framework", "Security", "-framework", "SwiftUI", str(swift_source), "-o", str(binary)], check=True)
            arch_bins.append(str(binary))
        subprocess.run(["/usr/bin/lipo", "-create", *arch_bins, "-output", str(executable)], check=True)
        shutil.copy2(project / "Resources/Info.plist", contents / "Info.plist")
        info = plistlib.loads((contents / "Info.plist").read_bytes())
        if chrome_store_id is not None:
            info["ExecutorChromeExtensionID"] = chrome_store_id
        if safari_companion is not None:
            from install.safari_v1 import signed_companion
            safari_companion = safari_companion.resolve()
            if safari_companion.name != "ExecutorSafari.app":
                raise ValueError("The signed Safari bundle must be named ExecutorSafari.app")
            signed_companion(safari_companion, safari_team_id, run)
            bundled = contents / "Resources/ExecutorSafari.app"
            subprocess.run(["/usr/bin/ditto", str(safari_companion), str(bundled)], check=True)
            signed_companion(bundled, safari_team_id, run)
            info["ExecutorSafariTeamID"] = safari_team_id
        (contents / "Info.plist").write_bytes(plistlib.dumps(info))
        tracked = subprocess.run(["git", "-C", str(source), "ls-files", "--error-unmatch", "executor/mcp_server.py"], capture_output=True).returncode == 0
        clean = not run("git", "-C", str(source), "status", "--porcelain", "--", ".")
        release = {"source_commit": run("git", "-C", str(source), "rev-parse", "HEAD") if tracked and clean else "uncommitted",
            "source_payload_sha256": hashlib.sha256(json.dumps(expected, sort_keys=True).encode()).hexdigest(),
            "payload_schema": expected["schema"], "server_version": expected["server_version"],
            "installer_version": info["CFBundleShortVersionString"], "payload": expected,
            "architectures": ["arm64", "x86_64"], "distribution": "unsigned local candidate; not clean-Mac verified"}
        if chrome_store_id is not None:
            release["chrome_store_extension_id"] = chrome_store_id
        if safari_team_id is not None:
            release["safari_team_id"] = safari_team_id
        (contents / "Resources/release.json").write_text(json.dumps(release, indent=2) + "\n")
        archive = dist / "Codex Executor Installer.zip"
        staged = stage / archive.name
        subprocess.run(["ditto", "-c", "-k", "--norsrc", "--keepParent", str(app), str(staged)], check=True)
        subprocess.run(["unzip", "-tq", str(staged)], check=True, stdout=subprocess.DEVNULL)
        if archive.exists():
            saved = runtime / "backups" / (hashlib.sha256(archive.read_bytes()).hexdigest() + ".zip")
            if not saved.exists(): shutil.copy2(archive, saved)
        staged.replace(archive)
        print(json.dumps({"archive": str(archive), "sha256": hashlib.sha256(archive.read_bytes()).hexdigest(), **{k:v for k,v in release.items() if k != "payload"}}, indent=2))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--chrome-store-id")
    parser.add_argument("--safari-companion", type=Path)
    parser.add_argument("--safari-team-id")
    args = parser.parse_args()
    build(args.source, args.chrome_store_id, args.safari_companion, args.safari_team_id)
