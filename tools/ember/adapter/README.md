# NVIDIA checks for the Ember Mojo 1.3.0 SDK

These Linux x86-64 checks run the staged `1.3.0+ember.1` compiler against a local RTX 5060 Ti. Upstream Mojo 1.3.0 already contains the NVPTX traits, lowering and object backend that the 1.2.0 fork had to import, so this fork has no adapter code of its own. The checks confirm that the source build behaves like the official 1.3.0 CLI on this host.

## Target selection

- Explicit `--target-accelerator` takes priority and needs no GPU.
- Without it, Mojo 1.3.0 asks MAX for the default accelerator, as the official CLI does. Under WSL this reports `nvidia:sm_120a` even with `CUDA_VISIBLE_DEVICES` empty or `-1`. The 1.2.0 fork's own CUDA query honoured those masks. It is gone, so check.sh records the masked answers without asserting host-only compilation.
- Staging uses the MAX 26.8.0 runtime libraries and libNVPTX.so via LD_LIBRARY_PATH. The bare command expects a trusted SDK search path.

## Isolated checks

From the parent directory with the prepared stage:

```bash
CUDA_VISIBLE_DEVICES="" python3 adapter/sdk.py stage/lib/libNVPTX.so
bash adapter/check.sh
PATH="$PWD/.runtime/bin:$PATH" bash adapter/libraries.sh
```

sdk.py requires only Python and the SDK library. It assembles PTX through the CUDA PTX Compiler API for sm_90a, sm_120 and sm_120a with optimized, full debug and line info, and checks that malformed PTX returns error 3. This probes the library ABI separately from the compiler.

check.sh uses the staged compiler and a per-run cache. It tests explicit target selection despite a mask, a per-kernel SM90 cubin despite an SM75 host option, a malformed inline PTX diagnostic, and automatic GPU detection and execution. bad_ptx.mojo is deliberately invalid. A successful build of it, a frontend-only error or a compiler crash must fail the check.

libraries.sh covers the library patches on the GPU:

- The verifier rejects an illegal bool bitcast with the specific diagnostic, and host and device boolean fills pass.
- The random-state test passes. compat.mojo replays 256 states through both the standard library and Ember's Philox adapter in probes/ember_init.mojo.
- The load-cache assembly test passes, run.mojo checks 18 GPU output lanes, and asm.mojo checks the `ld.global` forms for SM80 and SM120.
- The graph builder suite passes, including the replay reset test.
- numeric.mojo prints 256 default `exp`, `log`, `tanh`, sigmoid, `pow` and bfloat16 results. Their SHA-256 must equal the output of official Mojo 1.3.0 (421b1046) on the same host and GPU, which shows the fork leaves default math unchanged.

The numerical SHA is specific to this GPU and driver. probes/ember_init.mojo is an unmodified copy of [Ember's initialization module](https://github.com/nico-byte/ember/blob/e15891f7fc11aa6b1730be16ae446f64baa679a0/ember/nn/init.mojo) under the included Apache-2.0 license in probes/EMBER_LICENSE.
