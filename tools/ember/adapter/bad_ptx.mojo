from std.compile import compile_info
from std.sys._assembly import inlined_assembly
from max.gpu.host import get_gpu_target


def cannot_assemble(dst: Pointer[Int32, MutAnyOrigin]):
    inlined_assembly[
        "ember_invalid_ptx_instruction $0;",
        NoneType,
        has_side_effect=True,
        constraints="r",
    ](Int32(1))
    dst[] = 1


def main():
    var cubin = compile_info[
        cannot_assemble, emission_kind="object", target=get_gpu_target["sm_90a"]()
    ]().asm.as_bytes()
    print(len(cubin))
