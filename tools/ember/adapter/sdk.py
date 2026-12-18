"""Linux-only control for the SDK ABI used by the local C++ adapter."""

import ctypes as c
import sys
from hashlib import sha256
from pathlib import Path

library = Path(sys.argv[1]).resolve(strict=True)
api = c.CDLL(str(library))
uint = c.c_uint
ptr = c.c_void_p
size = c.c_size_t
byte_string = c.c_char_p
P = c.POINTER


def fn(name, *args):
    function = getattr(api, "nvPTXCompiler" + name)
    function.argtypes = args
    function.restype = c.c_int
    return function


version = fn("GetVersion", P(uint), P(uint))
create = fn("Create", P(ptr), size, byte_string)
destroy = fn("Destroy", P(ptr))
compile_ptx = fn("Compile", ptr, c.c_int, P(byte_string))
get_size = fn("GetCompiledProgramSize", ptr, P(size))
get_data = fn("GetCompiledProgram", ptr, ptr)
log_size = fn("GetErrorLogSize", ptr, P(size))
get_log = fn("GetErrorLog", ptr, ptr)


def check(result):
    if result:
        raise RuntimeError(f"PTX compiler API error {result}")


def assemble(arch, debug, opt, invalid=False):
    instruction = "ember_invalid_ptx_instruction;" if invalid else "ret;"
    code = (
        f".version 8.7\n.target {arch}\n.address_size 64\n"
        f".visible .entry control() {{ {instruction} }}\n"
    ).encode()
    args = [b"--gpu-name=" + arch.encode(), f"--opt-level={opt}".encode()]
    if debug:
        args.append(debug.encode())
    h = ptr()
    check(create(c.byref(h), len(code), code))
    try:
        n = size()
        err = compile_ptx(h, len(args), (byte_string * len(args))(*args))
        if invalid:
            assert err != 0
            check(log_size(h, c.byref(n)))
            log = c.create_string_buffer(n.value)
            check(get_log(h, log))
            assert b"ember_invalid_ptx_instruction" in log.value
            print("invalid input diagnostic", err, log.value.decode().strip())
        else:
            check(err)
            check(get_size(h, c.byref(n)))
            buf = c.create_string_buffer(n.value)
            check(get_data(h, buf))
            assert buf.raw[:4] == b"\x7fELF", buf.raw[:4]
            assert buf.raw[49] == int(arch[3:].rstrip("a")), buf.raw[48:52]
            print(arch, debug or "optimized", "level", opt, "ELF size", n.value)
    finally:
        check(destroy(c.byref(h)))


major, minor = uint(), uint()
check(version(c.byref(major), c.byref(minor)))
print(library.name, sha256(library.read_bytes()).hexdigest(), major.value, minor.value)
for target in ("sm_90a", "sm_120", "sm_120a"):
    for flag, level in (("", 4), ("-g", 0), ("--generate-line-info", 4)):
        assemble(target, flag, level)
assemble("sm_90a", "", 4, invalid=True)
