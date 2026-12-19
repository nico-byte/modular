# Build Mojo 1.3.0+ember.1 for NVIDIA

This Linux x86-64 experiment builds Mojo 1.3.0 from source with Ember's compiler and library patches. Upstream 1.3.0 already builds LLVM's NVPTX target and the Mojo NVPTX backend, so the fork carries no backend sources and no compiler plugin.

## Carried patches

Eight patches from the 1.2.0 fork change compiler or library behaviour. Official Mojo 1.3.0 (421b1046) still fails every reproducer below. One further commit adds a graph replay test.

| Patch | Behaviour | Regression check |
| --- | --- | --- |
| Boolean bitcast diagnostic | The POP verifier names an incompatible `bool` to `ui8` bitcast instead of failing in the pass manager | `pop-errors.mlir`, `compiler-repro.mojo` |
| Boolean GPU fills | Device, host and graph memsets store a boolean as one byte, in both the legacy and the dispatching `DeviceContext` | `test_bool_fill.mojo` |
| RNG state | `std.random.get_rng_state()` and `set_rng_state()` save and restore the Philox state | `test_random_state.mojo` |
| Read-only loads | `load[read_only=True]` keeps `.nc` through every width split, and scalar loads use correct PTX operands | `test_load_cache.mojo`, `adapter/probes/run.mojo` |
| `len(Ts)` folding | Dependent callback signatures can use the pack length | `pack_callback.mojo` |
| `//` after a pack | A named pack can end the inferred part of a parameter list | `inferred_pack.mojo` |
| Variadic callback thunks | The thunk forwards the matched parameters, not a trailing implicit origin | `splat_callback.mojo` |
| Callback count inference | Input and output counts are inferred from a fixed callback | `splat_inference.mojo` |

The fork drops two 1.2.0 patches. Upstream 1.3.0 contains the NVPTX backend that the fork used to carry. The opt-in accurate `exp`, `log` and `tanh` paths are dropped too, because Ember keeps its own formulas.

## Variadic callbacks

A named pack can end the inferred part of a parameter list. In
`def apply[*Ts: Movable, //, offset: Int](values: Tuple[*Ts])`, an
explicit `apply[3]((1, 2))` binds 3 to `offset` and infers two types
from the tuple. A bare star or an intervening keyword-only parameter
still precludes that separator.

The parser can also fold `len(Ts)` in a dependent callback signature
such as `def(Array[Int, len(Ts)]) thin -> Int`. The built-in
`TypeList` overload exposes the pack size during inference. A mismatched
array width remains an error. This change does not add a general
compile-time evaluator for arbitrary `Sized` implementations.

A fixed-arity callback can implement a variadic function type built with
`TypeList.Splat`. The conversion thunk uses the same parameter positions
as the type matcher. A trailing implicit origin no longer gets passed as
the SIMD width. The tests exercise three inputs and two outputs, repeated
integer parameters and a partially bound callback. They also check
rejection of the wrong arity, element type or width.

When a fixed callback supplies both lists, the parser can infer separate
input and output counts from its signature. For example, with the
[callback type and operator](../../Mojo/test/mojo-integration/splat_inference.mojo)
in the regression test, `widths[op]()` prints `3 2`. A fixed prefix
is excluded from the input count. Each element must still match its
generated type, including for nonuniform `TypeList.Tabulate` lists.
Counts must be direct outer `Int` parameters. The matcher does not
solve expressions such as `n + k` or bind a callback-local SIMD width
to the number of inputs. Mojo 1.3.0 renamed `TypeList.splat` and
`tabulate` to `Splat` and `Tabulate`. The old names still work with a
deprecation warning.

The test command below includes marker diagnostics, variadic binding,
pack inference, callback execution, and rejection of an incorrect width.

## Release recipe

Use a fresh Git checkout of the desired release or a clean checkout of the upstream tag with the release patch applied using `git apply --index`. From the repository root run the following in a fresh bash shell. Stay in tools/ember for the remaining commands.

```bash
cd tools/ember
bash runtime.sh
.runtime/bin/python -I build.py --check
.runtime/bin/python -I build.py
.runtime/bin/python -I stage.py
.runtime/bin/python -I verify.py stage
(cd stage && sha256sum --quiet -c ../reference.sha256)
bash smoke.sh
bash adapter/check.sh
PATH="$PWD/.runtime/bin:$PATH" bash adapter/libraries.sh
.runtime/bin/python -I build.py --test
```

The build host needs Git, bash, curl, binutils, uv, Python 3.12, glibc 2.34 or later, a working native toolchain, user systemd scopes, cgroup v2 and sufficient shared memory in /dev/shm. Use a Linux filesystem under WSL2. Dependency downloads need network access. The runtime probe uses nvidia-smi. The GPU assertions target the RTX 5060 Ti with driver 621.40. See [adapter tests](adapter/README.md) for what the GPU checks cover.

The scripts create .runtime and stage locally. Activation affects the current shell only.

```bash
source stage/activate.sh
mojo --version
mojo run kernel.mojo  # expect 42
```

Keep official SDKs in a separate shell. See [Ember validation](EMBER.md) for the application checks. No training data is needed.

## Release identity

The compiler sources are upstream `mojo/v1.3.0` (10bc34d0f7556a865a901890a862fc7d1e4fe06b) with the patches above. The version label is `1.3.0+ember.1` and the compiler stamp is the upstream tag's `10bc34d0`, so `mojo --version` prints `Mojo 1.3.0+ember.1 (10bc34d0)`. The source check compares the staged tree, excluding this recipe directory, to the source tree `2992a6c178470e1a7142eb4c0b2713a429f7dfd0` in a temporary Git index. It rejects unstaged changes and untracked sources. LLVM stays at `c009b1ee95790ee64fe322c581221de743c5389d`, the revision the 1.3.0 tag pins in `bazel/public-patches/llvm_source.bzl`.

Bazel builds the CLI, LLD, CompilerRT and std.mojoc in the production configuration, so compiler assertions are off as in the official SDK. With assertions on, upstream 1.3.0 aborts when a callback's result type fails to match a candidate overload, for example a two-result function passed where `def[w: Int](SIMD[d, w], SIMD[d, w]) -> SIMD[d, w]` is expected. The official CLI reports that mismatch as an ordinary error, and Ember's map overloads depend on it. The staged compiler precompiles max.mojoc using relative source paths for stable output. The pinned max-core 26.8.0 Linux wheel supplies libNVPTX, libAsyncRTMojoBindings, libmax, libMDriver, libMGPRT and libnixl. Only libmax and libAsyncRTMojoBindings link libMDriver, so the recipe takes the MAX runtime as one unmodified set. The recipe checks wheel hashes, installed file records and binary digests. The driver supplies libcuda. MAX 26.8.0 ships the same libNVPTX.so as 26.7.0.

The hashes in reference.sha256 cover the staged outputs of this recipe. Paths in manifest.json, caches and activation scripts are outside this comparison. Cross-machine and independent cold-build byte reproducibility remain unverified. For a source release, retain this recipe, the [license](../../LICENSE) and [notices](../../Licenses/). The patches change only Apache-licensed files. The boolean fill fix lives in the legacy host `DeviceContext` that the non-HAL `max` package uses and leaves the MAX-licensed dispatching `DeviceContext` under `max/_driver/max_license/` unchanged. Review the MAX License before publishing a source or SDK release, because max.mojoc and libMDriverCompilation.so are built from MAX-licensed sources. The embedded initialization test has its own [Ember license](adapter/probes/EMBER_LICENSE). Obtain the runtime separately under its own terms. Keep staged libraries and build outputs out of the release.

## Build resources

The wrapper uses six jobs, 12,000 MB scheduler memory, a 14 GiB scope limit, 1 GiB swap limit and a 60-minute guard per invocation. A cold build needs more than one invocation. Leave room for Bazel in addition to the 64 GiB free-space reserve. If interrupted, inspect the guard condition and repeat the same build command. The --check option verifies source and arguments without compiling. Remote action caching, remote execution and build event uploads are disabled.

- `EMBER_BAZEL_CACHE` sets an absolute cache root outside the repo. It defaults to a sibling directory named .ember-bazel.
- `EMBER_DISK_CACHE` sets the absolute action cache path. An empty value disables the disk action cache. Share only trusted caches.
- `EMBER_DISK_GUARDS` adds comma-separated mount and GiB pairs for host volumes behind dynamic WSL disks.
