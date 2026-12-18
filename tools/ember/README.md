# Build Mojo 1.2.0+ember.5.dev2 for NVIDIA

This Linux x86-64 experiment builds the stable Mojo frontend with built-in NVPTX support. The compiler source and backend are already in this repository. No compiler plugin or separate patch is required to build the fork.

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
`TypeList.splat`. The conversion thunk uses the same parameter positions
as the type matcher. A trailing implicit origin no longer gets passed as
the SIMD width. The tests exercise three inputs and two outputs, repeated
integer parameters and a partially bound callback. They also check
rejection of the wrong arity, element type or width.

When a fixed callback supplies both lists, the parser can infer separate
input and output counts from its signature. For example, with the
[callback type and operator](../../Mojo/test/mojo-integration/splat_inference.mojo)
in the regression test, `widths[op]()` prints `3 2`. A fixed prefix
is excluded from the input count. Each element must still match its
generated type, including for nonuniform `TypeList.tabulate` lists.
Counts must be direct outer `Int` parameters. The matcher does not
solve expressions such as `n + k` or bind a callback-local SIMD width
to the number of inputs.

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

The build host needs Git, bash, curl, binutils, uv, Python 3.12, glibc 2.34 or later, a working native toolchain, user systemd scopes, cgroup v2 and sufficient shared memory in /dev/shm. Use a Linux filesystem under WSL2. Dependency downloads need network access. The runtime probe uses nvidia-smi. The GPU assertions target the RTX 5060 Ti with driver 621.40. See [adapter tests](adapter/README.md) for numerical limits and the optional PDL overlap test that timed out on both stock and patched compilers.

The scripts create .runtime and stage locally. Activation affects the current shell only.

```bash
source stage/activate.sh
mojo --version
mojo run kernel.mojo  # expect 42
```

Keep official SDKs in a separate shell. See [Ember validation](EMBER.md) for the pinned application checkout and Python tests. No training data is needed.

## Release identity

The development snapshot builds on 76d7900c9ea5ea68b67e77712084e4cdcfd4caaa with the local count inference patch. The sources are based on upstream 527d069ee11a41ac5320af1f9402db0a66b2b868. The compiler retains the tested base stamp `0d89f5ee` from the stable Ember patches. The actual backend commit is `7c1d695a7c6991f5cb58c64b5f8868798dadaef1`. The compiler and standard library changes through `46b7ad404e3004b837817e18e0621bfbe42c846f` use that same base stamp. The source check compares the staged tree, excluding this recipe directory, to the source tree `65b9b015190977480338d875023202844cd121eb` in a temporary Git index. It rejects unstaged changes and untracked sources. LLVM remains pinned at 8d4fc8f1d17e64e1826346a0230a87b50ec371e4.

Bazel builds the CLI, LLD, CompilerRT and std.mojoc. The staged compiler precompiles max.mojoc using relative source paths for stable output. The pinned max-core 26.7.0 Linux wheel supplies libNVPTX, libAsyncRTMojoBindings, libmax, libMGPRT and libnixl. The recipe checks wheel hashes, installed file records and binary digests. The driver supplies libcuda. The assembler uses the nvPTXCompiler 13.4 API directly.

The 13 hashes in reference.sha256 cover the staged outputs of this recipe. Paths in manifest.json, caches and activation scripts are outside this comparison. Cross-machine and independent cold-build byte reproducibility remain unverified. For a source release, retain this recipe and the in-tree backend, [license](../../LICENSE), [notices](../../Licenses/) and [donor provenance](adapter/donor-files.txt). The embedded initialization test has its own [Ember license](adapter/probes/EMBER_LICENSE). Obtain the runtime separately under its own terms. Keep staged libraries and build outputs out of the release.

## Build resources

The wrapper uses six jobs, 12,000 MB scheduler memory, a 14 GiB scope limit, 1 GiB swap limit and a 60-minute guard per invocation. Leave room for Bazel in addition to the 64 GiB free-space reserve. If interrupted, inspect the guard condition and repeat the same build command. The --check option verifies source and arguments without compiling. Remote action caching, remote execution and build event uploads are disabled.

- `EMBER_BAZEL_CACHE` sets an absolute cache root outside the repo. It defaults to a sibling directory named .ember-bazel.
- `EMBER_DISK_CACHE` sets the absolute action cache path. An empty value disables the disk action cache. Share only trusted caches.
- `EMBER_DISK_GUARDS` adds comma-separated mount and GiB pairs for host volumes behind dynamic WSL disks.
