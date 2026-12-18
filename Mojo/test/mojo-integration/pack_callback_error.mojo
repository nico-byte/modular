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

# RUN: kgen-translate --mojo-enable-prebuilt-packages -import-mojo -verify-diagnostics %s -o /dev/null

from std.collections import Array


# expected-note @+1 {{function declared here}}
def apply[*Ts: Movable](
    values: Tuple[*Ts], callback: def(Array[Int, len(Ts)]) thin -> Int
) -> Int:
    return callback(Array[Int, len(Ts)](fill=1))


def triple(x: Array[Int, 3]) -> Int:
    return x[0] + x[1] + x[2]


def check_width():
    # expected-error @+2 {{value passed to 'callback' cannot be converted}}
    # expected-note @+1 {{.x.length of the first value}}
    print(apply((1, 2), triple))
