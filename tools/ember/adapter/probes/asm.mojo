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


def main():
    print(String(_compile_code[probe]()))
