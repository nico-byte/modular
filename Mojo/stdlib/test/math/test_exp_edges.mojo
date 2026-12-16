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

from std.math import exp, inf, isnan, log, nan, tanh
from std.testing import assert_equal, assert_true, TestSuite


def test_vector_exp_edges() raises:
    var x = SIMD[.float32, 8](
        nan[.float32](),
        inf[.float32](),
        -inf[.float32](),
        88.5,
        -92,
        -104,
        0,
        89,
    )
    var y = exp(x)
    assert_true(isnan(y[0]))
    assert_equal(y[1], inf[.float32]())
    assert_equal(y[2], 0)
    assert_true(y[3] < inf[.float32]())
    assert_true(y[4].to_bits() > 0)
    assert_equal(y[5], 0)
    assert_equal(y[6], 1)
    assert_equal(y[7], inf[.float32]())
    assert_equal(Int(exp(BFloat16(-92)).to_bits()), 1)
    var d = exp(SIMD[.float64, 4](709.6, -710.0, 710.0, -746.0))
    assert_true(d[0] < inf[.float64]())
    assert_true(d[1].to_bits() > 0)
    assert_equal(d[2], inf[.float64]())
    assert_equal(d[3], 0)


def test_tanh_log_edges() raises:
    var x = SIMD[.float32, 4](
        nan[.float32](), inf[.float32](), -inf[.float32](), -0.0
    )
    var y = tanh(x)
    assert_true(isnan(y[0]))
    assert_equal(y[1], 1)
    assert_equal(y[2], -1)
    assert_equal(y[3].to_bits(), x[3].to_bits())
    assert_true(isnan(tanh(nan[.float64]())))
    assert_true(abs(tanh(Float64(0.125)) - 0.12435300177159621) < 1e-16)
    assert_true(
        abs(log(Float32(1.0000001192092896)) - 1.1920928244535446e-7) < 2e-14
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
