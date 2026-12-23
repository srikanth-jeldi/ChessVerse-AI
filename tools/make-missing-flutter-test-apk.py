"""Create an unsigned fault-injection APK. Install ONLY on a disposable emulator."""
import sys
import zipfile
from pathlib import Path

source, target = map(Path, sys.argv[1:])
assert source.resolve() != target.resolve()
removed = []
with zipfile.ZipFile(source) as original, zipfile.ZipFile(target, 'w') as broken:
    for entry in original.infolist():
        if entry.filename.startswith('lib/') and entry.filename.endswith('/libflutter.so'):
            removed.append(entry.filename)
            continue
        if entry.filename.startswith('META-INF/'):
            continue
        broken.writestr(entry, original.read(entry.filename))
assert removed, 'No engine library found: refusing a meaningless test'
print('Removed engine binaries:', ', '.join(removed))
