"""Verify one local stage or compare staged hashes without relying on absolute paths."""

import hashlib
import json
import sys
from pathlib import Path


def verified(root):
    manifest = json.loads((root / "manifest.json").read_text())
    for name in (
        "bin/mojo",
        "bin/lld",
        "lib/mojo/std.mojoc",
        "lib/mojo/max.mojoc",
        "lib/libNVPTX.so",
    ):
        if name not in manifest:
            sys.exit(f"Missing {name} in {root}")
    result = {}
    for name, metadata in manifest.items():
        path = (root / name).resolve(strict=True)
        if not path.is_relative_to(root.resolve()):
            sys.exit("Unexpected external link")
        with path.open("rb") as f:
            digest = hashlib.file_digest(f, "sha256").hexdigest()
        if digest != metadata["sha256"]:
            sys.exit(f"Hash mismatch in {path}")
        result[name] = digest
    print(f"Verified {len(result)} staged files in {root}")
    return result


if len(sys.argv) not in (2, 3):
    sys.exit("Expected one or two stage paths")
reference = verified(Path(sys.argv[1]))
if len(sys.argv) == 3:
    repeat = verified(Path(sys.argv[2]))
    for name in sorted(reference.keys() | repeat.keys()):
        print("same" if reference.get(name) == repeat.get(name) else "different", name)
    sys.exit(reference != repeat)
