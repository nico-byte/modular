from max.gpu.host import DeviceContext
from std.math import exp, log, tanh

comptime N = 8192


def kernel[d: DType, w: Int](p: Pointer[Scalar[d], MutUntrackedOrigin]):
    comptime assert d.is_floating_point()
    for i in range(0, N, w):
        var x = p.unsafe_load[width=w](i)
        p.unsafe_store(N + i, exp(x))
        p.unsafe_store(2 * N + i, log(abs(x)))
        p.unsafe_store(3 * N + i, tanh(x))


def check[d: DType, w: Int]() raises:
    with DeviceContext() as ctx:
        var host = ctx.enqueue_create_host_buffer[d](4 * N)
        var gpu = ctx.enqueue_create_buffer[d](4 * N)
        var state = UInt64(42)
        for i in range(N):
            state = state * 6364136223846793005 + 1442695040888963407
            var unit = Float64(state >> 11) * (1.0 / 9007199254740992.0)
            var v = (unit - 0.5) * 16
            if i % 4 == 0:
                v = unit * (193.0 if d == .float32 else 1456.0) - (
                    104.0 if d == .float32 else 746.0
                )
            elif i % 4 == 1:
                v = 1 + (unit - 0.5) * 0.0001
            elif i % 4 == 2:
                v = (unit - 0.5) * 0.0001
            host[i] = v.cast[d]()
            if i % 8 == 3:
                comptime if d == .float32:
                    host[i] = Float32(
                        from_bits=UInt32(state & 0x7FFFFF) | 1
                    ).cast[d]()
                else:
                    host[i] = Float64(
                        from_bits=(state & 0xFFFFFFFFFFFFF) | 1
                    ).cast[d]()
        ctx.enqueue_copy(gpu, host)
        ctx.synchronize()
        kernel[d, w](host.unsafe_ptr())
        ctx.enqueue_function[kernel[d, w]](
            gpu.unsafe_ptr(), grid_dim=1, block_dim=1
        )
        for device in range(2):
            if device:
                ctx.enqueue_copy(host, gpu)
                ctx.synchronize()
            for i in range(N):
                print(
                    d,
                    w,
                    device,
                    host[i].to_bits(),
                    host[N + i].to_bits(),
                    host[2 * N + i].to_bits(),
                    host[3 * N + i].to_bits(),
                )


def main() raises:
    check[.float32, 1]()
    check[.float32, 8]()
    check[.float64, 1]()
    check[.float64, 8]()
