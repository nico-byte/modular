# NVIDIA adapter for the stable Mojo sources

This is a local Linux x86-64 experiment for a stable Ember toolchain.
The base is [Mojo 1.2.0](https://github.com/modular/modular/tree/527d069ee11a41ac5320af1f9402db0a66b2b868)
plus [Ember's stable patches](https://github.com/embergrad/modular/tree/0d89f5ee9ba97db9f101825f61e8910805f71a15).
The compiler, standard library and MAX sources remain based on that tag.
LLVM remains pinned to 8d4fc8f1d17e64e1826346a0230a87b50ec371e4. The
compiler requires new code and build changes, so its outputs have a
different identity from the official 2016d0cd SDK.

## Source and build

The seven C++ paths and two build changes are already in the fork at
commit `7c1d695a7c6991f5cb58c64b5f8868798dadaef1`. See the [build instructions](../README.md).
[Modular e6f980e1](https://github.com/modular/modular/tree/e6f980e12a8f9f559245fa17329115f85d038100/Mojo/lib)
provides the NVPTX traits, GPUCommon helpers, target lowering and object
backend. donor-files.txt lists the six original paths and Git blob IDs.
The original Apache 2.0 with LLVM exceptions headers and paths remain
intact. Five files are byte-identical to their source blobs. The backend
has a new adapter in emitObject. The seventh path is the stable CLI
Compilation.cpp with a new Linux device query.

## Adapter contract

- Explicit --target-accelerator takes priority. On Linux the CLI also
  queries libcuda.so.1 using cuInit, cuDeviceGet for visible ordinal zero
  and cuDeviceComputeCapability. The query creates no device context.
  A missing driver, unavailable symbol or query failure falls back to
  the CPU. No GPU is required for explicit cross-compilation.
- MAX availability checks and the public tag's bit-width rules remain
  active. Staging uses the stock MAX 26.7.0 runtime libraries and
  matching libNVPTX.so via LD_LIBRARY_PATH. The bare command expects a
  trusted SDK search path. This build does not implement external
  assembler selection via MODULAR_NVPTX_COMPILER_PATH or a plugin loader.
- The [PTX Compiler API](https://docs.nvidia.com/cuda/ptx-compiler-api/)
  is resolved dynamically at assembly time. The adapter checks for all
  seven required entry points. It uses the architecture of the LLVM
  target machine that emitted the kernel, even when the CLI default
  differs. The adapter translates Mojo optimization level 3 to CUDA's
  level 4, selects -g at level 0 for full debug, and emits line info
  for line tables. An assembly failure reports the target, return
  code and compiler log where available. Handles are released on every
  path after successful creation. It does not interpret arbitrary
  linker options as assembler flags.
- The ABI declarations target the Linux C calling convention and 32-bit
  status codes, matching the staged SDK. The path requires separate
  verification for other hosts, drivers and SDK versions. This adapter
  does not add other GPU vendors, MLRT internals, debugger support, or
  multi-device placement logic. The SDK runtime libraries are external
  dependencies. No permission to redistribute them is implied.

## Isolated checks

From the parent directory with the prepared stage and an idle RTX 5060 Ti:

```bash
CUDA_VISIBLE_DEVICES="" python3 adapter/sdk.py stage/lib/libNVPTX.so
bash adapter/check.sh
```

sdk.py requires only Python and the SDK library. It checked the CUDA C
entry points with the device hidden using MAX 26.7.0 libNVPTX.so (API
13.4). All nine combinations of sm_90a, sm_120 and sm_120a with optimized,
full debug and line info produced an ELF cubin with the requested SM.
Malformed PTX returned error 3 and named the invalid instruction. This probes the ABI separately from the compiler.

check.sh uses the staged compiler and a per-run cache. It tests masked
CPU compilation, explicit target selection despite a mask, a per-kernel
SM90 cubin despite an SM75 host option, a malformed inline PTX diagnostic,
and automatic GPU detection and execution. bad_ptx.mojo is deliberately
invalid. A successful build of it, a frontend-only error or a compiler
crash must fail the check. The original CLI accepted this program up to
PTX assembly and reported the intended malformed instruction.

The official compiler in this WSL environment reported
nvidia:sm_120a at compile time for a visible device as well as empty
and -1 CUDA masks. Direct CUDA initialization returned no device under
either mask. The adapter's CLI query is intended to honor that driver
result. Compiled output may depend on the target chosen at build time.

The automatic-device check also inspects the actual kernel assembly.
In official Mojo 1.2.0, _accelerator_arch() returns nvidia:sm_120a by
default but nvidia:sm_120 when explicitly requested. Both emit the same
.target sm_120a. Distinguish the CLI architecture string from the
resolved target when comparing the backport.

## Results and tools for the six stable patches

The C++ adapter test passed on 1.2.0+ember.3 (0d89f5ee). Both masks
selected the CPU. The forced target was nvidia:sm_75 and the emitted
per-kernel cubin was SM90. The malformed instruction test failed with
PTX compiler code 3 and named the invalid instruction. Automatic
detection reported nvidia:sm_120, emitted .target sm_120a and executed
the kernel with result 42. The public CLI and this backport differ in
the automatic target name but produce the same architecture directive.
No automatic suffix adjustment was needed.

Use `bash adapter/libraries.sh` after the SDK is staged. It requires the
associated patched sources at the repository root, a visible RTX 5060 Ti and Python
with NumPy. Its numerical SHA and maximum error assertions are specific
to this configuration. The underlying controls passed on +ember.3:

- The verifier rejected an illegal bool bitcast with the specific
  diagnostic. Host and device boolean fills passed.
- Both random-state tests passed. A separate 256-case state interchange
  test exercised the Ember and standard-library Philox adapters.
- Both math tests passed. The 256 default numerical outputs matched
  official Mojo 1.2.0 (2016d0cd) byte for byte. With EMBER_ACCURATE_MATH
  enabled, sampled maximum errors in exp, log and tanh were 1, 1 and
  2 ULP respectively on CPU and GPU in float32 and float64, scalar and
  SIMD8. These are sample maxima.
- The load-cache assembly test passed and 18 GPU output lanes matched.
- The patched graph builder suite passed. The explicit recording
  regression independently verified the reset on three replays.

The optional `bash adapter/libraries.sh --pdl` test is separate because
the 1.2.0 release does not contain the later graph overlap test. This
probe extracts the primary, dependent, graph setup and checks from
[October's graph test](https://github.com/modular/modular/blob/e6f980e12a8f9f559245fa17329115f85d038100/max/kernels/test/gpu/device_context/test_device_graph_builder.mojo).
It asserts the PDL attribute is present and prints the marker and
readback before checking them. The +ember.3 run failed its overlap
assertion with marker 2 (timeout), while the readback was correct at
42. Do not rely on overlap on this stack.

The standalone graph reset fixture is derived from the tagged graph
builder test. The Modular-derived files retain their original license
headers. probes/ember_init.mojo is an unmodified copy of
[Ember's initialization module](https://github.com/embergrad/ember/blob/e15891f7fc11aa6b1730be16ae446f64baa679a0/ember/nn/init.mojo)
under the included Apache-2.0 license in probes/EMBER_LICENSE.

Final check: libraries.sh passed on +ember.3 including SM80 and SM120 PTX
inspection. The verifier lit target passed independently. The same
standalone PDL assertion also failed on stock Mojo 1.2.0 (2016d0cd) on
this GPU. Both stock and the new port returned marker 2 and readback
42 on the first explicit graph pair. This limitation predates the port.
To compare, use a fresh shell with the official SDK activated and run
`mojo run adapter/probes/pdl.mojo` under the same device conditions.
