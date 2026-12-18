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
from max.gpu.primitives.grid_controls import (
    PDLLevel,
    launch_dependent_grids,
    pdl_launch_attributes,
    wait_on_dependent_grids,
)
from std.reflection import get_function_name
from std.time import global_perf_counter_ns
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
    # The primary spins until its dependent sets `state[0]`. The dependent can
    # run that early only through a programmatic edge, so `state[1]` records
    # 1 for overlap and 2 for a timeout. `state[2]` is written after the spin
    # and copied to `state[3]` after the dependent's wait.
    @staticmethod
    def pdl_primary(state: Pointer[Int32, MutAnyOrigin], timeout_ns: UInt64):
        launch_dependent_grids()
        var start = global_perf_counter_ns()
        var overlapped = Int32(1)
        while state.unsafe_load[volatile=True]() == 0:
            if global_perf_counter_ns() - start > timeout_ns:
                overlapped = 2
                break
        state[unsafe_offset=1] = overlapped
        state[unsafe_offset=2] = 42

    @staticmethod
    def pdl_secondary(state: Pointer[Int32, MutAnyOrigin]):
        state.unsafe_store[volatile=True](Int32(1))
        wait_on_dependent_grids()
        state[unsafe_offset=3] = state[unsafe_offset=2]
def _check_pdl_pair(
    ctx: DeviceContext, pdl: Bool, recorded: Bool, mixed: Bool = False
) raises:
    var state = ctx.enqueue_create_buffer[.int32](4)
    var primary = ctx.compile_function[Kernels.pdl_primary]()
    var secondary = ctx.compile_function[Kernels.pdl_secondary]()
    var attrs = pdl_launch_attributes(PDLLevel.ON if pdl else PDLLevel.OFF)
    var timeout_ns = UInt64(100_000_000)

    def build(mut builder: DeviceGraphBuilder) raises {imm}:
        if recorded:
            with builder.recording_context() as rec:
                rec.enqueue_memset(state, Int32(0))
                rec.enqueue_function(
                    primary, state, timeout_ns, grid_dim=1, block_dim=1
                )
                rec.enqueue_function(
                    secondary,
                    state,
                    grid_dim=1,
                    block_dim=1,
                    attributes=attrs.copy(),
                )
        else:
            var reset = builder.add_memset(state, Int32(0))
            var first = builder.add_function(
                primary,
                state,
                timeout_ns,
                grid_dim=1,
                block_dim=1,
                dependencies=[reset],
            )
            var deps: List[type_of(first)] = [first]
            if mixed:
                deps.append(reset)
            _ = builder.add_function(
                secondary,
                state,
                grid_dim=1,
                block_dim=1,
                dependencies=deps^,
                attributes=attrs.copy(),
            )

    var graph = DeviceGraph.create(ctx, build)
    for _ in range(2):
        graph.replay()
        ctx.synchronize()
        with state.map_to_host() as host:
            # The driver may serialize a node that also has a full incoming
            # edge, so the mixed case checks ordering only.
            print("recorded", recorded, "pdl", pdl, "mixed", mixed, "marker", host[1], "readback", host[3])
            if not mixed:
                assert_equal(host[1], Int32(1 if pdl else 2))
            assert_equal(host[3], Int32(42))


def test_pdl_programmatic_edge(ctx: DeviceContext) raises:
    print(
        "Test that a PDL launch overlaps its kernel predecessor in a device"
        " graph and still waits for its writes."
    )
    if len(pdl_launch_attributes(PDLLevel.ON)) == 0:
        return
    _check_pdl_pair(ctx, pdl=True, recorded=False)
    _check_pdl_pair(ctx, pdl=True, recorded=True)
    _check_pdl_pair(ctx, pdl=True, recorded=False, mixed=True)
    # Without the attribute the edge stays full and the primary times out.
    _check_pdl_pair(ctx, pdl=False, recorded=False)


def main() raises:
    with DeviceContext() as ctx:
        assert_equal(len(pdl_launch_attributes(PDLLevel.ON)), 1)
        test_pdl_programmatic_edge(ctx)
        print("programmatic edge passed")
