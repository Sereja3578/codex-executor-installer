#!/usr/bin/env python3
"""Build a local candidate from the canonical private payload contract. No upload."""
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def build(source):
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
    expected = payload.manifest(source)
    dist = project / "dist"
    dist.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="candidate-", dir=runtime / "temp") as temp:
        stage = Path(temp)
        app = stage / "Codex Executor Installer.app"
        contents = app / "Contents"
        embedded = contents / "Resources/Executor"
        executable = contents / "MacOS/Codex Executor Installer"
        executable.parent.mkdir(parents=True)
        for name in payload.FILES:
            target = embedded / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / name, target)
        assert not payload.verify(embedded, expected)
        swift_sources = [str(project / "Sources" / f) for f in ("Installer.swift", "SetupProgress.swift")]
        arch_bins = []
        for arch in ("arm64", "x86_64"):
            binary = stage / arch
            subprocess.run(["xcrun", "swiftc", "-parse-as-library", "-O", "-target", arch + "-apple-macos13.0",
                "-module-cache-path", str(runtime / "build/module-cache"), "-framework", "AppKit",
                "-framework", "Security", "-framework", "SwiftUI", *swift_sources, "-o", str(binary)], check=True)
            arch_bins.append(str(binary))
        subprocess.run(["/usr/bin/lipo", "-create", *arch_bins, "-output", str(executable)], check=True)
        shutil.copy2(project / "Resources/Info.plist", contents / "Info.plist")
        info = plistlib.loads((contents / "Info.plist").read_bytes())
        tracked = subprocess.run(["git", "-C", str(source), "ls-files", "--error-unmatch", "server.py"], capture_output=True).returncode == 0
        clean = not run("git", "-C", str(source), "status", "--porcelain", "--", ".")
        release = {"source_commit": run("git", "-C", str(source), "rev-parse", "HEAD") if tracked and clean else "uncommitted",
            "source_payload_sha256": hashlib.sha256(json.dumps(expected, sort_keys=True).encode()).hexdigest(),
            "payload_schema": payload.PAYLOAD_SCHEMA, "server_version": payload.SERVER_VERSION,
            "installer_version": info["CFBundleShortVersionString"], "payload": expected,
            "architectures": ["arm64", "x86_64"], "distribution": "unsigned local candidate; not clean-Mac verified"}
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
    if len(sys.argv) != 2:
        raise SystemExit("Usage: build.sh /absolute/path/to/canonical/codex-executor")
    build(Path(sys.argv[1]))
