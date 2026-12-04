#!/usr/bin/env python3
"""Exercise production engine promotion in temporary files, without root/services/PF."""
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[2]
source = (repo / 'Sources/MimoDaemon/daemon.sh').read_text()
function = re.search(r'^promote_verified_engine\(\) \{\n.*?^\}', source, re.M | re.S).group()

def promote(staged, installed):
    return subprocess.run(['/bin/bash', '-c', function + '\npromote_verified_engine "$1" "$2"',
                           'test', str(staged), str(installed)], capture_output=True, text=True)

with tempfile.TemporaryDirectory(prefix='mimo-engine-promotion-') as tmp:
    root = Path(tmp)
    staged, installed, backup = (root / name for name in ['staged', 'installed', 'backup'])
    installed.write_bytes(b'previous engine')
    shutil.copy2(installed, backup)
    shutil.copyfile('/usr/bin/true', staged)
    staged.chmod(0o755)
    subprocess.run([str(staged)], check=True)  # Qualify this exact executable first.
    identity = staged.stat().st_dev, staged.stat().st_ino
    assert promote(staged, installed).returncode == 0
    assert (installed.stat().st_dev, installed.stat().st_ino) == identity
    assert not staged.exists()
    subprocess.run([str(installed)], check=True)
    print('PASS: replacement retains the qualified executable identity and remains executable')

    assert promote(staged, installed).returncode != 0
    assert (installed.stat().st_dev, installed.stat().st_ino) == identity
    print('PASS: missing staged executable fails without changing the installed engine')

    shutil.copy2(backup, installed)
    assert installed.read_bytes() == b'previous engine'
    print('PASS: the installer backup remains available for rollback after promotion')
