"""Inspect the actual local archive, not a duplicate build allowlist."""
import hashlib
import json
import plistlib
import sys
import zipfile
from pathlib import Path

archive = Path(__file__).resolve().parents[1] / 'dist/Codex Executor Installer.zip'
source = Path(sys.argv[1])
sys.path.insert(0, str(source))
from install import payload
with zipfile.ZipFile(archive) as z:
    root = 'Codex Executor Installer.app/Contents/'
    release = json.loads(z.read(root + 'Resources/release.json'))
    actual = {n[len(root+'Resources/Executor/'):] for n in z.namelist()
              if n.startswith(root+'Resources/Executor/') and not n.endswith('/')}
    expected = payload.manifest(source, v1=True)
    assert actual == set(expected['files']) | {'payload-manifest.json'}
    assert release['payload'] == expected == json.loads(z.read(root + 'Resources/Executor/payload-manifest.json'))
    assert release['payload_schema'] == expected['schema']
    assert release['server_version'] == expected['server_version']
    for name, entry in release['payload']['files'].items():
        data = z.read(root+'Resources/Executor/'+name)
        assert hashlib.sha256(data).hexdigest() == entry['sha256'], name
    info = plistlib.loads(z.read(root+'Info.plist'))
    assert release['installer_version'] == info['CFBundleShortVersionString']
    assert release.get('chrome_store_extension_id') == info.get('ExecutorChromeExtensionID')
    assert release.get('safari_team_id') == info.get('ExecutorSafariTeamID')
    safari_root = root + 'Resources/ExecutorSafari.app/Contents/'
    safari_files = {n[len(safari_root):] for n in z.namelist() if n.startswith(safari_root)}
    if release.get('safari_team_id'):
        assert {'Info.plist', 'Helpers/ExecutorSafariXPC', 'MacOS/ExecutorSafari',
                'PlugIns/ExecutorSafari Extension.appex/Contents/Info.plist'} <= safari_files
        safari_info = plistlib.loads(z.read(safari_root + 'Info.plist'))
        extension_info = plistlib.loads(z.read(
            safari_root + 'PlugIns/ExecutorSafari Extension.appex/Contents/Info.plist'))
        assert safari_info['ExecutorSafariWakeExtensionID'] == extension_info['CFBundleIdentifier']
        packaged_background = z.read(
            safari_root + 'PlugIns/ExecutorSafari Extension.appex/Contents/Resources/background.js')
        assert packaged_background == (source / 'executor/safari-extension/background.js').read_bytes()
    else:
        assert not safari_files
    assert payload.V1_CHROME_PAYLOAD_FILES <= actual
    assert not any('/.git/' in n or '/state/' in n or '/secrets/' in n for n in actual)
    print('PASS: exact allowlist, all SHA, source parity, installer version, no state/secrets')
