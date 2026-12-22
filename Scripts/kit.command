#!/bin/bash
# Run from an extracted release kit. No installed app or build cache needed.
set -euo pipefail
cd "$(dirname "$0")"
case "${0##*/}" in
    Verify.command) action=verify ;;
    Publish.command) action=publish ;;
    *) echo "Use the original Verify.command or Publish.command from the release kit." >&2; exit 1 ;;
esac
echo "Market Time Vim · kungbi/market-time-vim · $action"
shasum -a 256 Market-Pair.bundle Market-Pair-Source.zip Release/*.{zip,xml} Release/{SHA256SUMS,source-tree} \
    Verify.command Publish.command README.ko.md RELEASE.md | cmp - Kit.sha256
work=$(mktemp -d "${TMPDIR:-/tmp}/market-pair.XXXXXX")
trap 'rm -rf "$work"' EXIT
git clone --quiet --branch main ./Market-Pair.bundle "$work/MarketPair"
git -C "$work/MarketPair" remote set-url origin https://github.com/kungbi/market-time-vim.git
mkdir -p "$work/MarketPair/.build/release"
cp Release/{Market-Pair.zip,appcast.xml,SHA256SUMS,source-tree} "$work/MarketPair/.build/release/"
echo "Checking release files with Swift. The first check may take a minute."
"$work/MarketPair/Scripts/$action.sh"
if [[ "$action" == publish ]]; then
    cp "$work/MarketPair/.build/release/verified-commit" ./verified-commit
else
    echo "Offline check passed. No changes were made on GitHub."
fi
