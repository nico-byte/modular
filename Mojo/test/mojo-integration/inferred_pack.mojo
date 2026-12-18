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


def width[*Ts: Movable, //, offset: Int](values: Tuple[*Ts]) -> Int:
    return offset + len(Ts)


def width_only[*Ts: Movable, //](values: Tuple[*Ts]) -> Int:
    return len(Ts)


def check_pack():
    print(width[3]((1, 2)))
    print(width[offset=4]((1, 2, 3)))
    print(width_only((1, 2)))


# expected-error @below {{cannot specify '//' marker after '*' marker in parameter list}}
def invalid_pack_boundary[*Ts: Movable, x: Int, //, y: Int]():
    pass


# expected-error @below {{cannot specify '//' marker after '*' marker in parameter list}}
def invalid_bare_star[*, //, y: Int]():
    pass


# expected-error @below {{cannot have two '//' markers in the same parameter list}}
def duplicate_boundary[*Ts: Movable, //, y: Int, //]():
    pass
