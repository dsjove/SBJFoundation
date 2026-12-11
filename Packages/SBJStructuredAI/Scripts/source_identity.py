#!/usr/bin/env python3
"""Generate or verify the deterministic distributed Swift source fingerprint."""
import argparse
import hashlib
from pathlib import Path

root = Path(__file__).resolve().parent.parent
identity = root / 'Sources/SBJStructuredAI/Core/Backend/SBJAIBuildIdentity.swift'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true')
args = parser.parse_args()
digest = hashlib.sha256()
for path in sorted([root / 'Package.swift', *(root / 'Sources').rglob('*.swift')]):
    if path == identity:
        continue
    for data in (path.relative_to(root).as_posix().encode(), path.read_bytes()):
        digest.update(len(data).to_bytes(8, 'big'))
        digest.update(data)
content = ('/// Generated content identity for the distributed source revision.\n'
           'enum SBJAIBuildIdentity {\n'
           f'    static let diagnostic = "StructuredAI build: sha256:{digest.hexdigest()}"\n'
           '}\n')
if args.check:
    if identity.read_text() != content:
        parser.exit(1, 'Source fingerprint is stale.\n')
else:
    identity.write_text(content)
print(digest.hexdigest())
