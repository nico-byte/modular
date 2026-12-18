# ===----------------------------------------------------------------------=== #
# Copyright (c) 2026, Modular Inc. All rights reserved.
#
# Licensed under the Apache License v2.0 with LLVM Exceptions:
# https://llvm.org/LICENSE.txt
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
# ===----------------------------------------------------------------------=== #

from std.math import ceildiv
from max.gpu import global_idx
from max.gpu.host import DeviceContext
from std.reflection import get_function_name
from std.testing import (
    assert_equal,
    assert_false,
    assert_not_equal,
    assert_raises,
    assert_true,
)

from max.gpu.host import (
    DeviceBuffer,
    DeviceGraph,
    DeviceGraphBuilder,
    DeviceGraphCache,
    DeviceGraphInput,
)
from max.runtime.async_value import AnyAsyncValueRef


# GPU kernels live as static methods rather than module-level functions:
# `__functions_in_module()` in `main` materializes every module-level function
# as a host function value.
struct Kernels:
    @staticmethod
    def vec_add(
        output: Pointer[Float32, MutAnyOrigin],
        in0: Pointer[Float32, ImmutAnyOrigin],
        in1: Pointer[Float32, ImmutAnyOrigin],
        length_dev: Int32,
    ):
        var length = Int(length_dev)
        var tid = global_idx.x
        if tid >= length:
            return
        output[unsafe_offset=tid] = (
            in0[unsafe_offset=tid] + in1[unsafe_offset=tid]
        )

    @staticmethod
    def scaled_vec_add(
        output: Pointer[Float32, MutAnyOrigin],
        in0: Pointer[Float32, ImmutAnyOrigin],
        in1: Pointer[Float32, ImmutAnyOrigin],
        length_dev: Int32,
        scale: Float32,
    ):
        var length = Int(length_dev)
        var tid = global_idx.x
        if tid >= length:
            return
        output[unsafe_offset=tid] = (
            in0[unsafe_offset=tid] + in1[unsafe_offset=tid]
        ) * scale

    @staticmethod
    def fill_constant(
        output: Pointer[Float32, MutAnyOrigin],
        val_dev: Int32,
        length_dev: Int32,
    ):
        var val = Int(val_dev)
        var length = Int(length_dev)
        var tid = global_idx.x
        if tid >= length:
            return
        output[unsafe_offset=tid] = Float32(val)

    @staticmethod
    def add_in_place(
        buf: Pointer[Float32, MutAnyOrigin],
        delta_dev: Int32,
        length_dev: Int32,
    ):
        var delta = Int(delta_dev)
        var length = Int(length_dev)
        var tid = global_idx.x
        if tid >= length:
            return
        buf[unsafe_offset=tid] += Float32(delta)


def test_recording_context_resets_owner(ctx: DeviceContext) raises:
    comptime length = 17
    var buf = ctx.enqueue_create_buffer[.float32](length)
    var add = ctx.compile_function[Kernels.add_in_place]()

    def build(mut builder: DeviceGraphBuilder) raises {imm}:
        with builder.recording_context() as rec:
            rec.enqueue_memset(buf, Float32(0))
            rec.enqueue_function(
                add,
                buf,
                Int32(77),
                Int32(length),
                grid_dim=1,
                block_dim=32,
            )

    var graph = DeviceGraph.create(ctx, build)
    for i in range(3):
        # A reset executed only while building would leave this sentinel.
        buf.enqueue_fill(Float32(i + 1))
        graph.replay()
        ctx.synchronize()
        with buf.map_to_host() as host:
            for j in range(length):
                assert_equal(host[j], Float32(77))


def main() raises:
    with DeviceContext() as ctx:
        test_recording_context_resets_owner(ctx)
    print("Three reset replays passed")
