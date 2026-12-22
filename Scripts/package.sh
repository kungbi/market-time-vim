#!/bin/bash
# Package an already built and signed Market Time Vim app. No network access needed.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -z "$(git status --porcelain)" ]] || { echo "Commit changes before packaging." >&2; exit 1; }
app=".build/Market Time Vim.app"
info="$app/Contents/Info.plist"
key="${MARKET_PAIR_SIGNING_KEY:-$HOME/.local/share/market-pair/signing/ed25519}"
sign=.build/sparkle/bin/sign_update
if [[ ! -s "$key" ]]; then
    echo "Set MARKET_PAIR_SIGNING_KEY to the private signing key matching SUPublicEDKey." >&2
    exit 1
fi
codesign --verify --deep --strict "$app"
cmp Support/App.plist "$info"
cmp Support/Widgets.plist "$app/Contents/PlugIns/MarketPairWidgets.appex/Contents/Info.plist"
version=$(plutil -extract CFBundleShortVersionString raw -o - "$info")
build=$(plutil -extract CFBundleVersion raw -o - "$info")
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$info")
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ && "$build" =~ ^[0-9]+$ ]]
[[ "$(plutil -extract CFBundleVersion raw -o - Support/Widgets.plist)" == "$build" ]]
[[ "$(plutil -extract CFBundleShortVersionString raw -o - Support/Widgets.plist)" == "$version" ]]
[[ "$(uname -m)" == arm64 ]] || { echo "Publish from Apple silicon." >&2; exit 1; }
out=$(mktemp -d .build/package.XXXXXX)
trap 'rm -rf "$out"' EXIT
archive=Market-Pair.zip
ditto -c -k --keepParent "$app" "$out/$archive"
unzip -tq "$out/$archive"
signature=$("$sign" --ed-key-file "$key" -p "$out/$archive")
size=$(stat -f %z "$out/$archive")
cat > "$out/appcast.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Market Time Vim</title>
    <sparkle:bundleIdentifier>local.marketpair.desktop</sparkle:bundleIdentifier>
    <item>
      <title>Market Time Vim $version</title>
      <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$minimum</sparkle:minimumSystemVersion>
      <sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>
      <enclosure url="https://github.com/kungbi/market-time-vim/releases/download/v$version/$archive" type="application/octet-stream" length="$size" sparkle:edSignature="$signature"/>
    </item>
  </channel>
</rss>
EOF
"$sign" --ed-key-file "$key" "$out/appcast.xml"
"$sign" --ed-key-file "$key" --verify "$out/appcast.xml"
"$sign" --ed-key-file "$key" --verify "$out/$archive" "$signature"
(cd "$out" && shasum -a 256 "$archive" appcast.xml > SHA256SUMS)
git rev-parse 'HEAD^{tree}' > "$out/source-tree"
./Scripts/verify.sh "$out"
mkdir -p .build/release
rm -f .build/release/verified-commit
mv "$out/$archive" "$out/appcast.xml" "$out/SHA256SUMS" "$out/source-tree" .build/release/
echo "Verified release v$version (build $build) in .build/release"
