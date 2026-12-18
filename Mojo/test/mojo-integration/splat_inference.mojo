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

# Infer counts from a concrete callback, then call the inferred signature.
comptime F = DType.float32
comptime Callback[n: Int, m: Int] = def[w: Int](
    * v: * TypeList.Splat[Trait=Movable, n, SIMD[F, w]]()
) thin -> Tuple[*TypeList.Splat[Trait=Movable, m, SIMD[F, w]]()]


def op[
    w: Int
](x: SIMD[F, w], y: SIMD[F, w], z: SIMD[F, w]) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x + y, y * z


def widths[n: Int, m: Int, //, f: Callback[n, m]]():
    print(n, m)


comptime input_count[n: Int, m: Int, //, f: Callback[n, m]] = n
comptime output_count[n: Int, m: Int, //, f: Callback[n, m]] = m


def evaluate[f: Callback[input_count[op], output_count[op]]]():
    var x = SIMD[F, 4](1)
    var a = f[4](x, x * 2, x * 7)
    print(a[0][0], a[1][3])


def two[w: Int](x: SIMD[F, w], y: SIMD[F, w]) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x, y


def square[n: Int, //, f: Callback[n, n]]():
    print(n)


comptime Prefix[n: Int, m: Int] = def[w: Int](
    x: SIMD[F, w], * v: * TypeList.Splat[Trait=Movable, n, SIMD[F, w]]()
) thin -> Tuple[*TypeList.Splat[Trait=Movable, m, SIMD[F, w]]()]


def prefixed[n: Int, m: Int, //, f: Prefix[n, m]]():
    print(n, m)


comptime varying[i: Int] = SIMD[F, 1 << i]
comptime Indexed[n: Int] = def[w: Int](
    * v: * TypeList.Tabulate[Trait=Movable, n, varying]()
) thin -> SIMD[F, w]


def indexed_op[w: Int](x: SIMD[F, 1], y: SIMD[F, 2], z: SIMD[F, 4]) -> SIMD[F, w]:
    return SIMD[F, w](x[0] + y[1] + z[3])


def indexed[n: Int, //, f: Indexed[n]]():
    print(n)


def main():
    # CHECK: 3 2
    widths[op]()
    # CHECK-NEXT: 3.0 14.0
    evaluate[op]()
    # CHECK-NEXT: 2
    square[two]()
    # CHECK-NEXT: 2 2
    prefixed[op]()
    # CHECK-NEXT: 3
    indexed[indexed_op]()
