from max.gpu.host.compile import _compile_code
from std.sys.info import _accelerator_arch


def write_value(dst: Pointer[Int32, MutAnyOrigin]):
    dst[] = 42


def main():
    print("accelerator", _accelerator_arch())
    print(String(_compile_code[write_value]()))
