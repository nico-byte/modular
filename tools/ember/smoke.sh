#!/bin/bash
# Exercise built-in NVIDIA code generation without a compiler plugin.
set -euo pipefail
cd "$(dirname "$0")"
source "${1:-stage}/activate.sh"
test "$(command -v mojo)" = "$(realpath "${1:-stage}")/bin/mojo"
mkdir -p "$MODULAR_HOME" "$XDG_CACHE_HOME" logs
output=$(mktemp -d "$PWD/smoke.XXXXXXXX")
mojo --version
mojo build --print-supported-accelerators > "$output/enabled.txt"
grep -E 'NVIDIA|sm_120' "$output/enabled.txt"
grep -q 'sm_120' "$output/enabled.txt"
test_root="$PWD"
mojo build --emit asm --target-triple x86_64-unknown-linux-gnu --target-accelerator nvidia:sm_120 -o "$output/out.s" "$test_root/emit_asm_gpu_kernel.mojo"
grep -hE '\.target|\.visible \.entry|add\.f32' "$output"/*.ptx | head -10
grep -q '\.target sm_120' "$output"/*.ptx
grep -q 'add\.f32' "$output"/*.ptx
mojo build -o "$output/cubin" "$test_root/compile_cubin.mojo"
"$output/cubin" |tee "$output/cubin.txt"
grep -q 'cubin sm: 90' "$output/cubin.txt"
mojo build -o "$output/kernel" kernel.mojo
"$output/kernel" |tee "$output/kernel.txt"
grep -qx '42' "$output/kernel.txt"
echo "Verified built-in NVPTX, PTX, cubin and execution in $output"
mojo build -o "$output/bool" test_bool_fill.mojo
"$output/bool"
if mojo build -o "$output/bad" compiler-repro.mojo > "$output/diagnostic.log" 2>&1; then
    echo "Boolean bitcast unexpectedly accepted"
    exit 1
fi
grep -F "'pop.bitcast' op input type '!kgen.scalar<bool>' and result type '!kgen.scalar<ui8>' are cast incompatible" "$output/diagnostic.log"
