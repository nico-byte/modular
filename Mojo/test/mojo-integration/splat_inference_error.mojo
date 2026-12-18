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

# Invalid callback element types, nonlocal counts and inference conflicts.
comptime F = DType.float32
comptime Callback[n: Int, m: Int] = def[w: Int](
    * v: * TypeList.Splat[Trait=Movable, n, SIMD[F, w]]()
) thin -> Tuple[*TypeList.Splat[Trait=Movable, m, SIMD[F, w]]()]


def op[
    w: Int
](x: SIMD[F, w], y: SIMD[F, w], z: SIMD[F, w]) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x + y, y * z


def bad_input[w: Int](
    x: SIMD[F, w], y: SIMD[DType.float64, w]
) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x, x


def bad_width[w: Int](
    x: SIMD[F, w], y: SIMD[F, 2 * w]
) -> Tuple[SIMD[F, w], SIMD[F, w]]:
    return x, x


def bad_result[w: Int](
    x: SIMD[F, w], y: SIMD[F, w]
) -> Tuple[SIMD[F, w], SIMD[DType.float64, w]]:
    return x, y.cast[DType.float64]()


# expected-note @+3 {{function declared here}}
# expected-note @+2 {{function declared here}}
# expected-note @+1 {{function declared here}}
def widths[n: Int, m: Int, //, f: Callback[n, m]]():
    pass


# expected-note @+1 {{function declared here}}
def square[n: Int, //, f: Callback[n, n]]():
    pass


# expected-note @+1 {{function declared here}}
def ambiguous[n: Int, m: Int, k: Int, //, f: Callback[n + k, m]]():
    pass


# expected-note @+1 {{function declared here}}
def unconstrained[n: Int, m: Int, k: Int, //, f: Callback[n, m]]():
    pass


comptime varying[i: Int] = SIMD[F, 1 << i]
comptime Indexed[n: Int] = def[w: Int](
    * v: * TypeList.Tabulate[Trait=Movable, n, varying]()
) thin -> SIMD[F, w]


def indexed_op[w: Int](x: SIMD[F, 1], y: SIMD[F, 4], z: SIMD[F, 4]) -> SIMD[F, w]:
    return SIMD[F, w](x[0] + y[1] + z[3])


# expected-note @+1 {{function declared here}}
def indexed[n: Int, //, f: Indexed[n]]():
    print(n)


comptime Fn[d: DType, m: Int] = def[w: Int](
    * v: * TypeList.Splat[Trait=Movable, w, SIMD[d, w]]()
) thin -> Tuple[*TypeList.Splat[Trait=Movable, m, SIMD[d, w]]()]


# expected-note @+1 {{function declared here}}
def local_count[m: Int, //, f: Fn[F, m]]():
    pass


def main():
    # expected-error @+1 {{invalid call to 'widths': value passed to 'f' cannot be converted}}
    widths[bad_input]()
    # expected-error @+1 {{invalid call to 'widths': value passed to 'f' cannot be converted}}
    widths[bad_width]()
    # expected-error @+1 {{invalid call to 'widths': value passed to 'f' cannot be converted}}
    widths[bad_result]()
    # expected-error @+1 {{invalid call to 'square': value passed to 'f' cannot be converted}}
    square[op]()
    # expected-error @+1 {{invalid call to 'ambiguous': failed to infer parameter}}
    ambiguous[op]()
    # expected-error @+1 {{invalid call to 'unconstrained': failed to infer parameter}}
    unconstrained[op]()
    # expected-error @+1 {{invalid call to 'indexed': value passed to 'f' cannot be converted}}
    indexed[indexed_op]()
    # expected-error @+1 {{invalid call to 'local_count': value passed to 'f' cannot be converted}}
    local_count[op]()
