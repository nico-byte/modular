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

# RUN: %mojo %s | FileCheck %s

from std.collections import Array


def apply[*Ts: Movable](
    values: Tuple[*Ts], callback: def(Array[Int, len(Ts)]) thin -> Int
) -> Int:
    return callback(Array[Int, len(Ts)](fill=1))


def pair(x: Array[Int, 2]) -> Int:
    return x[0] + x[1]


def triple(x: Array[Int, 3]) -> Int:
    return x[0] + x[1] + x[2]


@fieldwise_init
struct Custom(Sized):
    def __len__(self) -> Int:
        return 42


def main():
    # CHECK: 2 3 42
    print(apply((1, 2), pair), apply((1, True, 3), triple), len(Custom()))
