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
"""Boolean memset patterns must survive device and host buffer fills."""

from max.gpu.host import DeviceContext
from std.testing import assert_equal, TestSuite


def test_bool_fill() raises:
    comptime n = 17
    with DeviceContext() as ctx:
        var dev = ctx.enqueue_create_buffer[.bool](n)
        var host = ctx.enqueue_create_host_buffer[.bool](n)
        for step in range(2):
            var value = step == 0
            host.enqueue_fill(not value)
            ctx.synchronize()
            for i in range(n):
                assert_equal(Bool(host[i]), not value)
            dev.enqueue_fill(value)
            ctx.enqueue_copy(host, dev)
            ctx.synchronize()
            for i in range(n):
                assert_equal(Bool(host[i]), value)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
