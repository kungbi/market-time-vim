#!/bin/bash
# Assemble a portable copy of the committed source and the exact signed assets.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(git branch --show-current)" == main ]] || { echo "Use a clean main branch." >&2; exit 1; }
./Scripts/verify.sh
version=$(plutil -extract CFBundleShortVersionString raw -o - Support/App.plist)
name="Market-Pair-v$version"
out=${1:-.build/dist}
mkdir -p "$out"
[[ ! -e "$out/$name" && ! -e "$out/$name-Release-Kit.zip" ]] || {
    echo "Release kit already exists. Choose another output directory." >&2
    exit 1
}
temp=$(mktemp -d "$out/kit.XXXXXX")
trap 'rm -rf "$temp"' EXIT
kit="$temp/$name"
mkdir -p "$kit/Release"
cp .build/release/{Market-Pair.zip,appcast.xml,SHA256SUMS,source-tree} "$kit/Release/"
git archive --format=zip --prefix=MarketPair/ -o "$kit/Market-Pair-Source.zip" HEAD
git bundle create "$kit/Market-Pair.bundle" main HEAD
git bundle verify "$kit/Market-Pair.bundle"
cp RELEASE.md "$kit/"
cp Scripts/Kit.ko.md "$kit/README.ko.md"
for action in Verify Publish; do install -m 755 Scripts/kit.command "$kit/$action.command"; done
(cd "$kit" && shasum -a 256 Market-Pair.bundle Market-Pair-Source.zip Release/*.{zip,xml} Release/{SHA256SUMS,source-tree} \
    Verify.command Publish.command README.ko.md RELEASE.md > Kit.sha256)
(cd "$temp" && zip -qrX "$name-Release-Kit.zip" "$name")
unzip -tq "$temp/$name-Release-Kit.zip"
mv "$kit" "$temp/$name-Release-Kit.zip" "$out/"
echo "Ready in $out/$name. Run Verify.command offline or Publish.command to publish."
