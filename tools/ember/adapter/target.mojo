from std.sys.info import _accelerator_arch, has_accelerator


def main():
    comptime if has_accelerator():
        print("accelerator", _accelerator_arch())
    else:
        print("host-only")
