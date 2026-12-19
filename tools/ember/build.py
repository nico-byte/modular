"""Build the pinned Ember compiler from its Git checkout on Linux."""

import os
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

here = Path(__file__).resolve().parent
source = here.parents[1]
scratch = Path(
    os.environ.get("EMBER_BAZEL_CACHE", source.parent / ".ember-bazel")
).resolve()
if scratch.is_relative_to(source):
    sys.exit("Place the Bazel output root outside the compiler repository")
scratch.mkdir(exist_ok=True, parents=True)
os.chdir(source)
if "--scope-child" not in sys.argv:
    subprocess.run(["bash", str(here / "source-check.sh")], check=True)
disk_cache = os.environ.get("EMBER_DISK_CACHE", str(scratch / "disk-cache"))
if disk_cache and not Path(disk_cache).is_absolute():
    sys.exit("EMBER_DISK_CACHE must be absolute or empty")
if any(
    a not in {"--scope-child", "--test", "--runtime", "--check"} for a in sys.argv[1:]
):
    sys.exit("Usage: python3 build.py [--check] [--test|--runtime]")
test = "--test" in sys.argv
if "--scope-child" not in sys.argv and "--check" not in sys.argv:
    sys.exit(
        subprocess.call(
            [
                "systemd-run",
                "--user",
                "--scope",
                "-p",
                "MemoryMax=14G",
                "-p",
                "MemorySwapMax=1G",
                sys.executable,
                "-I",
                str(Path(__file__).resolve()),
                "--scope-child",
                *sys.argv[1:],
            ]
        )
    )
env = dict(
    os.environ,
    MODULAR_CRASH_REPORTING_ENABLED="0",
    MODULAR_TELEMETRY_ENABLED="false",
    ASPECT_TOOLS_TELEMETRY="-all",
    # Do not let tools/bazel choose a separate disk cache.
    GITHUB_REPOSITORY="modular/modular",
    BAZELISK_HOME=str(scratch / "bazelisk"),
)
args = [
    "./bazelw",
    "--batch",
    "--nosystem_rc",
    "--nohome_rc",
    "--host_jvm_args=-Xmx3500m",
    "--output_user_root=" + str(scratch / "bazel"),
    "test" if test else "build",
    "--remote_cache=",
    "--remote_downloader=",
    "--disk_cache=" + disk_cache,
    "--noremote_accept_cached",
    "--noremote_upload_local_results",
    "--remote_executor=",
    "--bes_backend=",
    "--bes_results_url=",
    "--sandbox_base=/dev/shm",
    "--repository_cache=" + str(scratch / "repository"),
    "--experimental_repository_cache_hardlinks",
    "--remote_download_outputs=toplevel",
    "--jobs=6",
    "--local_resources=memory=12000",
    "--local_resources=cpu=6",
    "--color=no",
    "--curses=no",
    "-c",
    "opt",
    "--//:mojo_version_label=+ember.1",
    # Fixed source stamp. See README.md for the source revision.
    "--//:modular_version_sha=10bc34d0",
    "--//:max_version_label=",
    "--//:release_type=production",
    # Match the official SDK: no compiler assertions. Skip the full debug
    # info that the production configuration otherwise adds.
    "--//:modular_config=production",
    "--copt=-g0",
    *(
        [
            "--nocache_test_results",
            "--test_output=errors",
            "//Mojo/test/kgen:pop-ir/pop-errors.mlir.test",
            "//Mojo/test/mojo-integration:splat_inference.mojo.test",
            "//Mojo/test/mojo-integration:splat_inference_error.mojo.test",
            "//Mojo/test/mojo-integration:splat_callback.mojo.test",
            "//Mojo/test/mojo-integration:splat_callback_error.mojo.test",
            "//Mojo/test/mojo-parser:precompile/function_thunks.mojo.test",
            "//Mojo/test/mojo-integration:pack_fn_ptr_indirect_call.mojo.test",
            "//Mojo/test/mojo-integration:runtime_variadic_pack_construction.mojo.test",
            "//Mojo/test/mojo-parser:exprs/fn_type_conversion.mojo.test",
            "//Mojo/test/mojo-parser:decls/fn_type_where_conversion.mojo.test",
            "//Mojo/test/mojo-parser:decls/fn_type_where_conversion_diags.mojo.test",
            "//Mojo/test/mojo-parser:function_types_diags.mojo.test",
            "//Mojo/test/mojo-integration:pack_callback.mojo.test",
            "//Mojo/test/mojo-integration:inferred_pack.mojo.test",
            "//Mojo/test/mojo-integration:pack_callback_error.mojo.test",
            "//Mojo/test/mojo-parser:decls/pack_diags.mojo.test",
            "//Mojo/test/mojo-parser:decls/packs.mojo.test",
            "//Mojo/test/mojo-parser:decls/fn_def_decls_diags.mojo.test",
            "//Mojo/test/mojo-parser:variadic_binding.mojo.test",
            "//Mojo/test/mojo-parser:variadic_binding_error.mojo.test",
            "//Mojo/stdlib/test/random:test_random_state.mojo.test",
        ]
        if test
        else ["//Mojo/stdlib/std:std", "//Mojo:CompilerRT"]
        if "--runtime" in sys.argv
        else [
            "//Mojo/tools/mojo:mojo",
            "//Mojo:CompilerRT",
            "//Mojo/stdlib/std:std",
            "@llvm-project//lld:lld",
        ]
    ),
]


reserves = {source: 64, scratch: 64}
mounts = {}
for item in os.environ.get("EMBER_DISK_GUARDS", "").split(","):
    if item:
        path, minimum = item.rsplit("=", 1)
        mounts[path] = int(minimum)


def low():
    for path, minimum in (reserves | mounts).items():
        try:
            if path in mounts and not os.path.ismount(path):
                print(f"Missing mount {path}", flush=True)
                return True
            if shutil.disk_usage(path).free < minimum * (1 << 30):
                print(f"Less than {minimum} GiB free on {path}", flush=True)
                return True
        except OSError as exc:
            print(f"Cannot check {path}: {exc}", flush=True)
            return True
    return False


if low():
    sys.exit("Insufficient reserve")
if "--check" in sys.argv:
    print("Validated source, guards and arguments", *args)
    sys.exit(0)
p = subprocess.Popen(args, env=env, start_new_session=True)
start = time.monotonic()
while p.poll() is None:
    if low() or time.monotonic() - start > 3600:
        print("Resource guard stopping build", flush=True)
        os.killpg(p.pid, signal.SIGTERM)
        try:
            p.wait(6)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
        sys.exit(1)
    time.sleep(1)
sys.exit(p.returncode)
