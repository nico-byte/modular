from max.gpu.host import DeviceContext
from std.math import exp, log, tanh, pow, nan, inf
from std.sys import is_gpu

comptime N = 64
comptime M = 10


def process[d: DType](p: Pointer[Scalar[d], MutUntrackedOrigin]):
    comptime assert d.is_floating_point()
    comptime W = 8
    for i in range(0, N, W):
        var x = p.unsafe_load[width=W](i)
        p.unsafe_store(N + i, exp(x))
        p.unsafe_store(2 * N + i, log(x))
        p.unsafe_store(3 * N + i, 1 / (1 + exp(-x)))
        p.unsafe_store(4 * N + i, tanh(x))
        p.unsafe_store(
            5 * N + i, pow(abs(x) + Scalar[d](0.0625), SIMD[d, W](1.25))
        )
        p.unsafe_store(6 * N + i, x.ne(x).cast[d]())
        p.unsafe_store(8 * N + i, exp(x.cast[.bfloat16]()).cast[d]())
        p.unsafe_store(
            9 * N + i, x.cast[.float32]().cast[.bfloat16]().cast[d]()
        )
        p.unsafe_store(
            7 * N + i, exp(x.cast[.float32]()).cast[.bfloat16]().cast[d]()
        )


def probe[d: DType]() raises:
    comptime assert d.is_floating_point()
    with DeviceContext() as ctx:
        var host = ctx.enqueue_create_host_buffer[d](N * M)
        var gpu = ctx.enqueue_create_buffer[d](N * M)
        var x: List[Float64] = [
            nan[.float64](),
            inf[.float64](),
            -inf[.float64](),
            -0.0,
            0.0,
            1.0,
            1.00000011920928955078125,
            0.999999940395355224609375,
            -92,
            88.5,
            89.0,
            -89.0,
            -103.5,
            -104.0,
            -745.0,
            -746.0,
            -710.0,
            709.6,
            710.0,
            -84,
            -11,
            0.000000001,
            0.125,
            -0.125,
            1.1089390193121365e-40,
        ]
        for i in range(N):
            host[i] = (
                x[i] if i < len(x) else Float64(i - len(x)) * 0.5 - 10.0
            ).cast[d]()
        ctx.enqueue_copy(gpu, host)
        ctx.synchronize()
        process[d](host.unsafe_ptr())
        ctx.enqueue_function[process[d]](
            gpu.unsafe_ptr(), grid_dim=1, block_dim=1
        )
        for pass_id in range(2):
            if pass_id:
                ctx.enqueue_copy(host, gpu)
                ctx.synchronize()
            for i in range(N):
                print(
                    d,
                    pass_id,
                    i,
                    host[i].to_bits(),
                    host[N + i].to_bits(),
                    host[2 * N + i].to_bits(),
                    host[3 * N + i].to_bits(),
                    host[4 * N + i].to_bits(),
                    host[5 * N + i].to_bits(),
                    host[6 * N + i].to_bits(),
                    host[7 * N + i].to_bits(),
                    host[8 * N + i].to_bits(),
                    host[9 * N + i].to_bits(),
                )


def main() raises:
    probe[.float32]()
    probe[.float64]()
