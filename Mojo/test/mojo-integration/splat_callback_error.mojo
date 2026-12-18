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

comptime F = DType.float32
comptime Callback = def[w: Int](
    * v: * TypeList.Splat[Trait=Movable, 1, SIMD[F, w]]()
) thin -> SIMD[F, w]


def wrong_arity[w: Int](x: SIMD[F, w], y: SIMD[F, w]) -> SIMD[F, w]:
    return x + y


def wrong_dtype[w: Int](x: SIMD[DType.float64, w]) -> SIMD[F, w]:
    return x.cast[F]()


def wrong_width[w: Int](x: SIMD[F, 2]) -> SIMD[F, w]:
    return SIMD[F, w](1)


# expected-note @+3 {{function declared here}}
# expected-note @+2 {{function declared here}}
# expected-note @+1 {{function declared here}}
def invoke[f: Callback]():
    pass


def main():
    # expected-error @+2 {{invalid call to 'invoke'}}
    # expected-note @+1 {{is aka}}
    invoke[wrong_arity]()
    # expected-error @+2 {{invalid call to 'invoke'}}
    # expected-note @+1 {{is aka}}
    invoke[wrong_dtype]()
    # expected-error @+2 {{invalid call to 'invoke'}}
    # expected-note @+1 {{is aka}}
    invoke[wrong_width]()
