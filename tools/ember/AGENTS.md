# Ember compiler and SDK maintenance

This guidance supplements the [upstream instructions](../../AGENTS.md) for
`tools/ember/` in the `embergrad/modular` fork. Keep the upstream file intact.
For compiler or library edits elsewhere, also read the guidance in that subtree.

## Compatibility

- Work from the requested revision of `ember/mojo-1.3.0`. Preserve the
  Mojo 1.3.0 frontend, the LLVM revision it pins and the MAX 26.8.0 runtime
  unless the task explicitly changes the baseline. The 1.2.0 toolchain lives
  on `ember/mojo-1.2.0`. This recipe targets Linux x86-64 with NVIDIA
  support. Under WSL2, build on the Linux filesystem.
- Keep stock and candidate SDKs in separate shells and Python environments.
  Isolate import, formula and CUDA caches. Check the actual driver path,
  `mojo --version` and loaded extension before comparing results. The stock
  Python distribution version alone cannot identify the active compiler.
- Reproduce compiler bugs with small positive and negative Mojo cases. For
  callback changes, check explicit and inferred counts, SIMD widths, forwarded
  arguments and diagnostics for wrong types or arity. Preserve the stock
  Ember fallback. See [supported inference](README.md#variadic-callbacks).

## Build and validation

Follow the [release recipe](README.md#release-recipe) from a fresh checkout.
In `tools/ember`, run `bash runtime.sh` then `.runtime/bin/python -I build.py --check`
for preflight. The source check rejects unstaged edits and untracked files
before comparing the Git index without this recipe directory. Use an isolated
checkout and `git apply --index` for patch validation. Keep the source check,
resource limits and disabled remote uploads in place.

- Use `build.py` for the guarded Bazel build and `build.py --test` for the
  focused compiler tests. Run `stage.py` and `verify.py stage` with the recipe
  interpreter. Compare all staged files listed in `reference.sha256`.
- Run `bash smoke.sh`, `bash adapter/check.sh` and
  `PATH="$PWD/.runtime/bin:$PATH" bash adapter/libraries.sh`. Confirm GPU
  execution returns 42. Report unavailable hardware or skipped checks.
- For application changes follow [Ember validation](EMBER.md). For performance
  claims compare matched, warmed stock and candidate workloads without
  competing builds. Record GPU, driver, source revisions, settings and timing
  spread. Separate compilation cost from execution and save Spark run IDs.

## Release preparation

- On a version change, align the build label, staging checks, source tree pin,
  tests and README. Record the actual source revision separately from the
  `10bc34d0` compiler stamp. Investigate digest changes before refreshing
  references. State whether reproduction reused a build cache.
- Keep source archives, SDK wheels and their checksums distinct. Preserve
  licenses, third-party notices and modification history. Review the
  MAX-licensed files under `max/_driver/max_license/` before publishing.
  Keep vendor binaries external to both distributions. Obtain the pinned runtime through its own packages.
- For wheels, audit contents and platform compatibility. Verify the pinned
  requirements with a fresh hash-checked install, then test `ember-mojo`
  and `ember-sdk exec python` alongside the unchanged official CLI.
  Keep build outputs, credentials and local caches out of Git. Publish only
  when requested, and verify tag target and public download hashes afterward.
