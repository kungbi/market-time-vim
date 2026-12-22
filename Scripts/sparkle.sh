#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.11.0
archive=".build/Sparkle-$version.tar.xz"
checksum=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
mkdir -p .build
if [[ ! -f "$archive" ]]; then
    curl -fL --proto '=https' --proto-redir '=https' --retry 2 \
        "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" \
        -o "$archive.part"
    mv "$archive.part" "$archive"
fi
echo "$checksum  $archive" | shasum -a 256 -c -
if [[ ! -f .build/sparkle/.verified-$checksum ]]; then
    dest=$(mktemp -d .build/Sparkle.XXXXXX)
    trap 'rm -rf "$dest"' EXIT
    tar -xf "$archive" -C "$dest" Sparkle.framework bin LICENSE
    codesign --verify --deep --strict "$dest/Sparkle.framework"
    touch "$dest/.verified-$checksum"
    rm -rf .build/sparkle
    mv "$dest" .build/sparkle
fi
