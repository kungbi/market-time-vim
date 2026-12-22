#!/bin/bash
# Offline preflight. Only the public key committed in Support/App.plist is used.
set -euo pipefail
cd "$(dirname "$0")/.."
dist=${1:-.build/release}
[[ -z "$(git status --porcelain)" ]] || { echo "Commit changes before release verification." >&2; exit 1; }
[[ "$(cat "$dist/source-tree")" == "$(git rev-parse 'HEAD^{tree}')" ]] || {
    echo "Release assets belong to another source tree. Repackage before publishing." >&2
    exit 1
}
(cd "$dist" && shasum -a 256 Market-Pair.zip appcast.xml | cmp - SHA256SUMS)
work=$(mktemp -d .build/verify.XXXXXX)
trap 'rm -rf "$work"' EXIT
swiftc -module-cache-path .build/cache Tests/VerifyRelease.swift -o "$work/verify"
"$work/verify" "$dist"
ditto -xk "$dist/Market-Pair.zip" "$work"
app="$work/Market Time Vim.app"
ext="$app/Contents/PlugIns/MarketPairWidgets.appex"
cmp Support/App.plist "$app/Contents/Info.plist"
cmp Support/Widgets.plist "$ext/Contents/Info.plist"
codesign --verify --strict --deep "$app"
codesign --verify --strict "$ext"
echo "Verified checksums, app, widget and source tree at $(git rev-parse --short HEAD)."
