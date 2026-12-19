# Optional Ember validation

The compiler and adapter tests in README.md use no training data. This page checks that the SDK serves Ember's generic maps, the feature that needs the fork.

No released Ember revision supports `1.3.0+ember.1` yet. Ember still pins Mojo 1.2.0, and its map selector accepts only `1.2.0+ember.5`. A revision that supports this SDK needs three changes:

- The Mojo 1.3.0 source port, because 1.3.0 removes `@__parameter` closures and bare `DeviceContext`.
- `"1.3.0+ember.1"` in `_SUPPORTED` in `python/ember_backend.py`.
- `TypeList.Splat` in `scripts/map_generic.mojo.in` and in the count probe in `python/ember_backend.py`, because 1.3.0 deprecates `TypeList.splat`.

Once such a revision exists, pin it here with its tree hash and the hashes of its packaged sources, as the 1.2.0 recipe did.

## Check generic maps

Use a fresh shell with an Ember checkout that has the three changes above, and the staged SDK at `$SDK`. The map check runs on the CPU and needs no PyTorch.

```bash
set -euo pipefail
work=$(mktemp -d)
uv venv --python 3.12 "$work/.venv"
uv pip install --python "$work/.venv/bin/python" mojo==1.3.0 max==26.8.0 numpy==2.3.4
source "$work/.venv/bin/activate"
source "$SDK/activate.sh"
test "$(command -v mojo)" = "$SDK/bin/mojo"
mojo --version  # Mojo 1.3.0+ember.1 (10bc34d0)
export XDG_CACHE_HOME=$work/cache EMBER_COMPILE_CACHE=$work/formula CUDA_VISIBLE_DEVICES=
EMBER_MAP_BACKEND=generic python -B test/check_map.py --generic --matrix
```

`check_map.py` stages the generic map, runs the shared map suite through it, checks that the compiler rejects seven invalid calls, and with `--matrix` compiles all 66 multi-output arities. Under the official 1.3.0 compiler the same Ember checkout falls back to the generated overloads, and `EMBER_MAP_BACKEND=generic` reports that the SDK is missing.
