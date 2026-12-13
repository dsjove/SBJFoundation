#!/usr/bin/env python3
"""Fingerprint package manifest and Swift production sources (path and content)."""
from pathlib import Path
import hashlib
import sys
root = Path(__file__).resolve().parents[1]
identity = root / "Sources/SBJStructuredAI/Core/Backend/SBJAIBuildIdentity.swift"
paths = [root / "Package.swift"] + [p for p in (root / "Sources").rglob("*.swift") if p != identity]
h = hashlib.sha256()
for p in sorted(paths, key=lambda p: p.relative_to(root).as_posix()):
    name = p.relative_to(root).as_posix().encode("utf-8")
    data = p.read_bytes()
    h.update(len(name).to_bytes(8, "big")); h.update(name)
    h.update(len(data).to_bytes(8, "big")); h.update(data)
value = h.hexdigest()
text = ("/// Generated content identity for the distributed source revision.\n"
        "enum SBJAIBuildIdentity {\n"
        f'    static let diagnostic = "StructuredAI build: sha256:{value}"\n'
        "}\n")
if "--check" in sys.argv:
    if identity.read_text() != text:
        raise SystemExit("Source identity mismatch")
else:
    identity.write_text(text)
print(value)
