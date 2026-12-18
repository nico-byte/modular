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

# A reference pack contributes a trailing implicit origin to the thunk.
# The fixed-arity callback must receive w, not that origin.
comptime F = DType.float32
comptime Callback[n: Int, m: Int] = def[w: Int](
    * v: * TypeList.splat[Trait=Movable, n, SIMD[F, w]]()
) thin -> Tuple[*TypeList.splat[Trait=Movable, m, SIMD[F, w]]()]


def op[
    w: Int
](x: SIMD[F, w], y: SIMD[F, w], z: SIMD[F, w]) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x + y, y * z


def invoke[f: Callback[3, 2]]():
    var x = SIMD[F, 4](1)
    var a = f[4](x, x * 2, x * 7)
    print(a[0][0], a[1][3])


# The leading clarifying parameter p and both explicit parameters are Int.
# Bind each by position, even when the expected signature has an extra origin.
comptime Fn[p: Int] = def[w: Int, k: Int](
    * v: * TypeList.splat[Trait=Movable, 2, SIMD[F, w]]()
) thin -> Tuple[SIMD[F, w], SIMD[F, p]]


def specialized[
    p: Int, w: Int, k: Int
](x: SIMD[F, w], y: SIMD[F, w]) -> Tuple[SIMD[F, w], SIMD[F, p]]:
    return x + SIMD[F, w](w), SIMD[F, p](y[0] + Float32(k + p))


def bind[p: Int, f: Fn[p]]():
    var a = f[4, 17](SIMD[F, 4](1), SIMD[F, 4](2))
    print(a[0][3], a[1][p - 1])


def dispatch[p: Int]():
    bind[p, specialized[p, ...]]()


def main():
    # CHECK: 3.0 14.0
    invoke[op]()
    # CHECK-NEXT: 5.0 27.0
    dispatch[8]()
