# Optional Ember validation

The compiler and adapter tests in README.md use no training data. The optional checks below target [Ember commit e15891f7](https://github.com/embergrad/ember/tree/e15891f7fc11aa6b1730be16ae446f64baa679a0). Use this exact source revision. The metadata version 0.4.6 by itself cannot distinguish local snapshots.

Use a fresh shell in the rebuilt SDK directory. Set SDK to the appropriate path before activation. These commands create an isolated Python environment and may download a large CUDA-enabled PyTorch distribution. Ensure your platform has a compatible PyTorch 2.15.0 wheel and driver. They preserve the upstream Mojo and MAX package requirements for Python glue. The actual extension is compiled explicitly with the selected compiler.

```bash
set -euo pipefail
base=$PWD
SDK=$base/stage
.runtime/bin/python -I verify.py "$SDK"
work=$(mktemp -d "$base/ember-test.XXXXXXXX")
cd "$work"
rev=e15891f7fc11aa6b1730be16ae446f64baa679a0
git init -q ember-src
git -C ember-src fetch --no-tags --depth=1 https://github.com/embergrad/ember.git "$rev"
git -C ember-src checkout -q --detach "$rev"
test "$(git -C ember-src rev-parse HEAD)" = "$rev"
test "$(git -C ember-src rev-parse HEAD^{tree})" = dac7ee1eedc63ff0cf48e9bb430bd5a8adfda025
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python mojo==1.2.0 max==26.7.0 numpy==2.3.4 \
  pillow==12.0.0 pytest==9.2.0 torch==2.15.0
uv build --wheel --out-dir "$work/dist" ember-src
.venv/bin/python -m zipfile -e dist/ember_mojo-0.4.6-*.whl "$work/installed"
unset PYTHONHOME LD_PRELOAD
(cd installed && sha256sum --quiet -c "$base/ember-sources.sha256")
source .venv/bin/activate
source "$SDK/activate.sh"
test "$(command -v mojo)" = "$SDK/bin/mojo"
export PYTHONPATH=$work/installed PYTHONDONTWRITEBYTECODE=1 OPENBLAS_NUM_THREADS=1
export XDG_CACHE_HOME=$work/cache CUDA_CACHE_PATH=$work/cuda EMBER_COMPILE_CACHE=$work/formula
export SDK
mojo build "$PYTHONPATH/ember/_ext.mojo" --emit shared-lib -o "$PYTHONPATH/ember/_ext.so"
python -B - <<'PY'
import os
from pathlib import Path
from mojo.run import _mojo_env
sdk = Path(os.environ["SDK"])
env = _mojo_env()
assert Path(env["MODULAR_MOJO_MAX_DRIVER_PATH"]).samefile(sdk / "bin/mojo")
assert Path(env["MODULAR_MOJO_MAX_IMPORT_PATH"]).samefile(sdk / "lib/mojo")
import ember
assert Path(ember._ext.__file__).samefile(Path(os.environ["PYTHONPATH"]) / "ember/_ext.so")
assert ember.gpu_count() > 0
print("Loaded", ember._ext.__file__)
PY
cd ember-src
python -B -m pytest -p no:cacheprovider -q --tb=short \
  test/python/test_math_numerics.py test/python/test_numerics.py test/python/test_gpu.py \
  test/python/test_modules.py test/python/test_checkpoint.py test/python/test_data_pipeline.py \
  experiments/yolo/test_ember_model.py experiments/yolo/test_quality_model.py
```

The local comparison reused a previously built wheel with SHA256 `9283e0fdf7678297232a0bcc5f9f99c2ab5cf2a30f9dc5330e2c81be75dde87b` and checked all 100 Python and Mojo source files. A fresh anonymous checkout and wheel build produced SHA256 `4265954e0a04b973b81374799b7f9ac43ec43b22eb91627fc720c79f0d0ad722`. All 100 source files matched byte for byte. Only METADATA and RECORD differed, due to the newer Python README packaged in the description. The included ember-sources.sha256 checks the source payload independently of packaging metadata. Check the source revision, extension location and selected SDK before interpreting the results.

No dataset is needed for the synthetic graph, model, loss and checkpoint tests. Larger detector experiments require separately prepared Open Images data and local telemetry. See the [experiment guide](https://github.com/embergrad/ember/blob/e15891f7fc11aa6b1730be16ae446f64baa679a0/experiments/yolo/README.md) and [input pipeline](https://github.com/embergrad/ember/blob/e15891f7fc11aa6b1730be16ae446f64baa679a0/experiments/yolo/LOADER.md). Neither datasets nor model weights are included here.
