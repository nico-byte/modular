"""Measure runtime provenance without inheriting active development SDKs."""

import ctypes
import hashlib
import subprocess
from importlib.metadata import distribution

d = distribution("max-core")
assert d.version == "26.7.0"
print("max-core", d.version)
for name in ("libNVPTX.so", "libAsyncRTMojoBindings.so"):
    path = d.locate_file("modular/lib/" + name)
    with path.open("rb") as f:
        print(name, hashlib.file_digest(f, "sha256").hexdigest())
api = ctypes.CDLL(str(d.locate_file("modular/lib/libNVPTX.so")))
major = ctypes.c_int()
minor = ctypes.c_int()
assert api.nvPTXCompilerGetVersion(ctypes.byref(major), ctypes.byref(minor)) == 0
print(f"nvPTXCompiler API {major.value}.{minor.value}")
print(
    subprocess.check_output(
        ["nvidia-smi", "--query-gpu=name,driver_version,compute_cap", "--format=csv"],
        text=True,
    )
)
