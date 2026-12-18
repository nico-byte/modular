from max.gpu.host.compile import _compile_code
from max.gpu.host import DeviceContext
from max.gpu.memory import CacheOperation, load
from std.testing import assert_equal


def probe(
    src: Pointer[Float32, ImmutAnyOrigin], dst: Pointer[Float32, MutAnyOrigin]
):
    dst[unsafe_offset=0] = load[read_only=True](src)
    dst[unsafe_offset=1] = load[cache_policy=CacheOperation.GLOBAL](src, 1)
    dst[unsafe_offset=2] = load[prefetch_size=128](src, 2)
    dst[unsafe_offset=3] = load(src, 3)
    dst.unsafe_offset(4).unsafe_store(
        load[width=4, read_only=True, alignment=16](src, 4)
    )
    dst.unsafe_offset(8).unsafe_store(
        load[width=4, read_only=True, alignment=16](src.unsafe_offset(8))
    )
    dst.unsafe_offset(12).unsafe_store(load[width=4, alignment=16](src, 12))
    dst.unsafe_offset(16).unsafe_bitcast[UInt64]().unsafe_store(
        load[read_only=True](src.unsafe_offset(16).unsafe_bitcast[UInt64]())
    )


def main() raises:
    with DeviceContext() as ctx:
        var src = ctx.enqueue_create_buffer[.float32](18)
        var dst = ctx.enqueue_create_buffer[.float32](18)
        with src.map_to_host() as vals:
            for i in range(18):
                vals[i] = Float32(i * 3 - 14) / 8.0
        ctx.enqueue_function[probe](src, dst, grid_dim=1, block_dim=1)
        ctx.synchronize()
        with dst.map_to_host() as got:
            for i in range(18):
                assert_equal(got[i], Float32(i * 3 - 14) / 8.0)
    print("18 lanes verified")
