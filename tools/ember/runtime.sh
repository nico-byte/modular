#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -e .runtime ]]; then echo "Use a fresh destination without .runtime/" >&2; exit 1;fi
uv venv --no-project --python 3.12 .runtime
uv pip install --python .runtime/bin/python --require-hashes --only-binary=:all: --no-deps --link-mode copy -r runtime.txt -r test-requirements.txt
.runtime/bin/python -I versions.py
