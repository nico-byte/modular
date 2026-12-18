#!/bin/bash
# Libraries used by the local stable NVPTX SDK, with a prebuilt CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
source stage/activate.sh
test "$(command -v mojo)" = "$PWD/stage/bin/mojo"
out=$(mktemp -d "$PWD/adapter/library.XXXXXXXX")
export XDG_CACHE_HOME="$out/cache"
mkdir "$XDG_CACHE_HOME"
echo "Results $out"
mojo --version | tee "$out/version.txt"
if [[ "${1:-}" = --pdl ]]; then
    # Deliberately separate, later upstream test. A timeout is a failure.
    mojo run adapter/probes/pdl.mojo 2>&1 | tee "$out/pdl.log"
    exit 0
fi
mojo run test_bool_fill.mojo > "$out/bool.txt"
if mojo build compiler-repro.mojo -o "$out/invalid" > "$out/diagnostic.log" 2>&1; then
    echo "Expected invalid bool bitcast to fail" >&2
    exit 1
fi
grep -Fq "'pop.bitcast' op input type '!kgen.scalar<bool>' and result type '!kgen.scalar<ui8>' are cast incompatible" "$out/diagnostic.log"
for f in ../../Mojo/stdlib/test/random/test_random_state.mojo \
         ../../Mojo/stdlib/test/math/test_exp_edges.mojo \
         ../../max/kernels/test/gpu/memory/test_load_cache.mojo \
         ../../max/kernels/test/gpu/device_context/test_device_graph_builder.mojo \
         adapter/probes/{regression,run,compat,dense,numeric}.mojo; do
    name=$(basename "$f" .mojo)
    flags=()
    if [[ "$name" == test_exp_edges || "$name" == dense ]];then
        flags=(-D EMBER_ACCURATE_MATH=1)
    fi
    mojo run "${flags[@]}" "$f" > "$out/$name.txt"
    echo "$name passed"
done
grep -qx 'Three reset replays passed' "$out/regression.txt"
grep -qx '18 lanes verified' "$out/run.txt"
grep -qx '256 matched state and replay sequences' "$out/compat.txt"
test "$(wc -l < "$out/numeric.txt")" -eq 256
# Original official 2016d0cd SDK output on the same host and GPU.
echo "b5f0a088579a31631010ffe56cbd63494be058ced1992654f6cfcb686ad4d187  $out/numeric.txt" | sha256sum --check
python3 adapter/probes/dense.py "$out/dense.txt" | tee "$out/ulp.txt"
test "$(grep -Fc '[1, 1, 2]' "$out/ulp.txt")" -eq 8
for arch in sm_80 sm_120; do
    mojo run --target-accelerator "nvidia:$arch" adapter/probes/asm.mojo > "$out/$arch.ptx"
    for instruction in nc.u32 cg.u32 L2::128B.u32 u32 v4.u32 nc.u64; do
        grep -Fq "ld.global.$instruction " "$out/$arch.ptx"
    done
    test "$(grep -Fc 'ld.global.nc.v4.u32 ' "$out/$arch.ptx")" -eq 2
done
echo PASS
