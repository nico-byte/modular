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

from std.random import (
    get_rng_state,
    random_float64,
    randn_float64,
    seed,
    set_rng_state,
)
from std.testing import assert_equal, assert_raises, TestSuite


def test_partial_restore() raises:
    seed(42)
    var empty = get_rng_state()
    assert_equal(empty[10], 4)
    var first = random_float64()
    var saved = get_rng_state()
    assert_equal(saved[10], 2)
    var second = random_float64()
    var normal = randn_float64()
    var tail = get_rng_state()
    seed(0)
    set_rng_state(saved)
    saved[0] = 0
    assert_equal(random_float64(), second)
    assert_equal(randn_float64(), normal)
    assert_equal(get_rng_state(), tail)
    set_rng_state(empty)
    assert_equal(random_float64(), first)


def test_invalid_state() raises:
    seed(87)
    var saved = get_rng_state()
    with assert_raises():
        set_rng_state([])
    for i in range(11):
        var bad = saved.copy()
        bad[i] = -1
        with assert_raises():
            set_rng_state(bad)
        bad[i] = 4294967296 if i < 10 else 5
        with assert_raises():
            set_rng_state(bad)
        assert_equal(get_rng_state(), saved)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
