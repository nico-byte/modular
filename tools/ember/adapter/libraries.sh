#!/bin/bash
# Libraries used by the local NVPTX SDK, with a prebuilt CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
source stage/activate.sh
test "$(command -v mojo)" = "$PWD/stage/bin/mojo"
out=$(mktemp -d "$PWD/adapter/library.XXXXXXXX")
export XDG_CACHE_HOME="$out/cache"
mkdir "$XDG_CACHE_HOME"
echo "Results $out"
mojo --version | tee "$out/version.txt"
mojo run test_bool_fill.mojo > "$out/bool.txt"
if mojo build compiler-repro.mojo -o "$out/invalid" > "$out/diagnostic.log" 2>&1; then
    echo "Expected invalid bool bitcast to fail" >&2
    exit 1
fi
grep -Fq "'pop.bitcast' op input type '!kgen.scalar<bool>' and result type '!kgen.scalar<ui8>' are cast incompatible" "$out/diagnostic.log"
for f in ../../Mojo/stdlib/test/random/test_random_state.mojo \
         ../../max/kernels/test/gpu/memory/test_load_cache.mojo \
         ../../max/kernels/test/gpu/device_context/test_device_graph_builder.mojo \
         adapter/probes/{run,compat,numeric}.mojo; do
    name=$(basename "$f" .mojo)
    mojo run "$f" > "$out/$name.txt"
    echo "$name passed"
done
grep -qx 'Test a memset recorded in a graph runs on every replay.' "$out/test_device_graph_builder.txt"
grep -qx '18 lanes verified' "$out/run.txt"
grep -qx '256 matched state and replay sequences' "$out/compat.txt"
test "$(wc -l < "$out/numeric.txt")" -eq 256
# Official Mojo 1.3.0 (421b1046) output on the same host and GPU.
echo "cd3a58454c4ddf212bea3e9c7aedaa2b4ac2bd1a35d2988fa77f78c1304a7bd3  $out/numeric.txt" | sha256sum --check
for arch in sm_80 sm_120; do
    mojo run --target-accelerator "nvidia:$arch" adapter/probes/asm.mojo > "$out/$arch.ptx"
    for instruction in nc.u32 cg.u32 L2::128B.u32 u32 v4.u32 nc.u64; do
        grep -Fq "ld.global.$instruction " "$out/$arch.ptx"
    done
    test "$(grep -Fc 'ld.global.nc.v4.u32 ' "$out/$arch.ptx")" -eq 2
done
echo PASS
