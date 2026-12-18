from std.memory import bitcast


def main():
    var x = SIMD[DType.bool, 1](True)
    print(UInt64(Int(bitcast[DType.uint8, 1](x))))
