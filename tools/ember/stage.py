"""Stage the isolated compiler from the actual Bazel build and its ELF closure."""

import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from importlib.metadata import distribution
from pathlib import Path

root = Path(__file__).resolve().parent
os.chdir(root)
source = root.parents[1]
subprocess.run(["bash", root / "source-check.sh"], check=True)
b = (source / "bazel-bin").resolve(strict=True)
out = root / "stage"
if out.exists():
    sys.exit("Use a fresh destination without stage/")
tmp = Path(tempfile.mkdtemp(prefix="stage.new-", dir=root))
lib = tmp / "lib"
manifest = {}
pinned = {
    "libmax.so": "5e288f45cd65e012ef60285aa69b23fa5fbd45fa154008494cb1bce714abcc61",
    "libMGPRT.so": "e60e4b63dee3db35c0f3362e4c3e9731362b25c1d7bcfc7fbf0d7cc773b7b5af",
    "libnixl.so": "511e0269799f67c5ec177940dd5f9b96cb94928dd1e56dba084f8e39cab0aefa",
    "libNVPTX.so": "2d5286253f857744c0068fa8ad31382240661a327fd6c709c8560fae7c664de3",
    "libAsyncRTMojoBindings.so": "b3730f099070ee7535e84ccc4771028c92110a4fdfafeff01c0a48305648a92a",
}


def install(src, dst):
    src = src.resolve(strict=True)
    dst.parent.mkdir(exist_ok=True, parents=True)
    shutil.copy2(src, dst)
    with dst.open("rb") as f:
        manifest[str(dst.relative_to(tmp))] = {
            "source": str(src),
            "sha256": hashlib.file_digest(f, "sha256").hexdigest(),
        }


def read_dynamic(src):
    return subprocess.check_output(["readelf", "-d", str(src)], text=True)


def dependencies(src):
    return re.findall(r"\(NEEDED\).*?\[(.*?)\]", read_dynamic(src))


def collect():
    files = {}
    for folder, dirs, names in os.walk(b):
        dirs[:] = [
            d
            for d in dirs
            if not d.endswith(".runfiles") and d not in ("_objs", "_pic_objs")
        ]
        for n in names:
            if ".so" in n or n in ("max.mojoc", "std.mojoc", "lld"):
                p = Path(folder) / n
                if p.is_file():
                    files.setdefault(n, []).append(p)
    return files


paths = collect()


def choose(name):
    choices = paths.get(name, [])
    if not choices:
        raise FileNotFoundError(f"{name}, available: {sorted(paths)}")
    choices.sort(key=lambda p: (p.is_symlink(), len(str(p))))
    return choices[0]


install(source / "LICENSE", tmp / "LICENSE")
shutil.copytree(source / "Licenses", tmp / "Licenses")
install(b / "Mojo/tools/mojo/mojo", tmp / "bin/mojo")
install(choose("lld"), tmp / "bin/lld")
for name in ("std.mojoc",):
    install(choose(name), lib / "mojo" / name)

official = distribution("max-core")
assert official.version == "26.7.0"
for name in pinned:
    entry = next(f for f in official.files if str(f) == "modular/lib/" + name)
    original = entry.locate()
    if not original.resolve(strict=True).is_relative_to(Path(sys.prefix).resolve()):
        sys.exit(f"Unexpected max-core location outside selected venv for {name}")
    with original.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != pinned[name]:
            sys.exit(f"Unexpected SHA256 for {name}")
    assert (
        base64.urlsafe_b64encode(hashlib.sha256(original.read_bytes()).digest())
        .decode()
        .rstrip("=")
        == entry.hash.value
    )
    paths[name] = [original]
needed = [*pinned, "libKGENCompilerRTShared.so", *dependencies(tmp / "bin/mojo")]
seen = set()
while needed:
    name = needed.pop(0)
    if name in seen:
        continue
    seen.add(name)
    if name not in paths:
        if re.fullmatch(
            r"(ld-linux-x86-64|lib(c|stdc\+\+|gcc_s|m|dl|pthread|rt|z|zstd|tinfo|uuid|util|atomic|cuda|resolv|xml2|crypt|numa|edit|ffi|bsd|lzma))\.so(\.\d+)*",
            name,
        ):
            continue
        raise RuntimeError(f"unresolved {name}, available: {sorted(paths)}")
    target = lib / name
    install(choose(name), target)
    needed.extend(dependencies(target))
env = dict(os.environ, LD_LIBRARY_PATH=str(lib) + ":/usr/lib/wsl/lib")
for path in [tmp / "bin/mojo", *lib.rglob("*.so*")]:
    check = subprocess.check_output(["ldd", str(path)], env=env, text=True)
    if "not found" in check or "/bazel/" in check or "site-packages/" in check:
        raise RuntimeError(f"{path}: {check}")
(tmp / "activate.sh").write_text("""# Source in a fresh bash shell.
root=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$root/bin:$PATH"
export MODULAR_MOJO_MAX_PACKAGE_ROOT="$root"
export MODULAR_MOJO_MAX_IMPORT_PATH="$root/lib/mojo"
export MODULAR_MOJO_MAX_DRIVER_PATH="$root/bin/mojo"
unset MODULAR_COMPILER_PLUGINS MODULAR_NVPTX_COMPILER_PATH
export MODULAR_NVPTX_LIBRARY_PATH="$root/lib/libNVPTX.so"
export LD_LIBRARY_PATH="$root/lib:/usr/lib/wsl/lib"
export XDG_CACHE_HOME="$root/cache"
export MODULAR_HOME="$root/config"
export MODULAR_TELEMETRY_ENABLED=false MODULAR_CRASH_REPORTING_ENABLED=0
export MODULAR_MAX_PACKAGE_ROOT="$root"
unset root
""")
subprocess.run(
    [
        "bash",
        "-euc",
        'source "$1/activate.sh"; cd "$2"; mojo precompile max/mojo/max -o "$1/lib/mojo/max.mojoc"',
        "precompile",
        tmp,
        source,
    ],
    check=True,
)
generated = lib / "mojo/max.mojoc"
manifest["lib/mojo/max.mojoc"] = {
    "source": "max/mojo/max with staged compiler and std.mojoc",
    "sha256": hashlib.sha256(generated.read_bytes()).hexdigest(),
}
(tmp / "manifest.json").write_text(json.dumps(manifest, indent=2))
if out.exists():
    sys.exit(f"stage already exists, candidate available at {tmp}")
tmp.rename(out)
print("Installed", len(manifest), "artifacts under", out)
