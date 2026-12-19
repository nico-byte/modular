#!/bin/bash
# Linux, visible RTX 5060 Ti. No inherited plugins or compilation caches.
set -euo pipefail
cd "$(dirname "$0")/.."
source stage/activate.sh
test "$(command -v mojo)" = "$PWD/stage/bin/mojo"
test -z "${MODULAR_COMPILER_PLUGINS:-}"
out=$(mktemp -d "$PWD/adapter/run.XXXXXXXX")
echo "Results $out"
export XDG_CACHE_HOME="$out/cache"
mkdir -p "$XDG_CACHE_HOME"
ulimit -c 0
mojo --version | tee "$out/version.txt"
# Mojo 1.3.0 resolves the default accelerator through MAX, like the official
# CLI. Under WSL it reports the GPU even with an empty or -1 CUDA mask, so
# only record the masked answers here.
for mask in empty minus; do
    visible=""
    if [[ "$mask" == minus ]]; then visible=-1; fi
    CUDA_VISIBLE_DEVICES="$visible" mojo run adapter/target.mojo | tee "$out/$mask.txt"
done
# Explicit target is independent of visible devices. A different per-kernel
# target must win during assembly, so verify ELF e_flags rather than PTX alone.
CUDA_VISIBLE_DEVICES="" mojo run --target-accelerator nvidia:sm_75 adapter/target.mojo | tee "$out/forced.txt"
grep -Eq '^accelerator (nvidia:)?sm_75$' "$out/forced.txt"
CUDA_VISIBLE_DEVICES="" mojo run --target-accelerator nvidia:sm_75 compile_cubin.mojo | tee "$out/cross.txt"
grep -qx 'cubin sm: 90' "$out/cross.txt"
# Require a meaningful assembler error rather than accepting a frontend
# diagnostic, a silent empty object, or an assembler crash.
if CUDA_VISIBLE_DEVICES="" mojo build --target-accelerator nvidia:sm_75 adapter/bad_ptx.mojo -o "$out/invalid" >"$out/invalid.log" 2>&1; then
    echo "Expected malformed PTX to fail" >&2
    exit 1
fi
grep -F 'Not a name of any known instruction' "$out/invalid.log"
grep -F 'ember_invalid_ptx_instruction' "$out/invalid.log"
test ! -e "$out/invalid"
# Automatic dispatch, including reuse of the same host source across masks.
mojo run adapter/target.mojo | tee "$out/auto.txt"
grep -Eq '^accelerator (nvidia:)?sm_120a?$' "$out/auto.txt"
mojo run adapter/default_ptx.mojo > "$out/default.ptx"
grep -E "^accelerator|^\.target" "$out/default.ptx"
grep -Eq "^\.target sm_120a([ ,]|$)" "$out/default.ptx"
mojo run kernel.mojo | tee "$out/result.txt"
grep -qx '42' "$out/result.txt"
echo PASS
