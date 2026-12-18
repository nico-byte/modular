#!/bin/bash
# Verify the pinned backend tree even in a shallow clone of the recipe commit.
set -euo pipefail
cd "$(dirname "$0")/../.."
test "$(git rev-parse --show-toplevel)" = "$PWD"
git diff --exit-code --stat --
untracked=$(git ls-files --others --exclude-standard | head -n 10 || true)
if [[ -n "$untracked" ]]; then
    echo "Use a clean checkout. Untracked paths include $untracked" >&2
    exit 1
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
tree=$(git write-tree)
export GIT_INDEX_FILE="$tmp/index"
git read-tree "$tree"
git rm --quiet --cached -r --ignore-unmatch -- tools/ember
expected=76f3802d252785eb55cc5f8ed12cdb1edd29ca90
actual=$(git write-tree)
if [[ "$actual" != "$expected" ]]; then
    echo "Expected backend tree $expected, found $actual" >&2
    exit 1
fi
