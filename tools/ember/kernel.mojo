from max.gpu.host import DeviceContext
def kernel(dst: Pointer[Int32, MutAnyOrigin]):
    dst[] = 42

def main() raises:
    with DeviceContext() as ctx:
        var dev = ctx.enqueue_create_buffer[.int32](1)
        var host = ctx.enqueue_create_host_buffer[.int32](1)
        ctx.enqueue_function[kernel](dev.unsafe_ptr(), grid_dim=1, block_dim=1)
        ctx.enqueue_copy(host, dev)
        ctx.synchronize()
        print(host[0])
