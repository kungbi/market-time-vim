#!/bin/bash
# Publish exactly the committed main branch and the verified, prebuilt assets.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
repo=kungbi/market-time-vim
target="https://github.com/$repo.git"
version=$(plutil -extract CFBundleShortVersionString raw -o - Support/App.plist)
tag="v$version"
dist=.build/release
fail() { echo "$*" >&2; exit 1; }
command -v gh >/dev/null || fail "Install GitHub CLI and run gh auth login."
[[ "$(git branch --show-current)" == main && "$(git remote get-url --push origin)" == "$target" ]] \
    || fail "Expected main and origin $target"
[[ -z "$(git status --porcelain)" ]] || fail "Commit source changes before publishing."
[[ -f "$dist/appcast.xml" && -f "$dist/Market-Pair.zip" ]] || fail "Run ./Scripts/package.sh first."
commit=$(git rev-parse HEAD)
[[ "$(cat "$dist/source-tree")" == "$(git rev-parse HEAD^{tree})" ]] || fail "Repackage this commit before publishing."
(cd "$dist" && shasum -a 256 -c SHA256SUMS)
.build/verify-release "$dist"
.build/sparkle/bin/sign_update --verify --ed-key-file "${MARKET_PAIR_SIGNING_KEY:-$HOME/.local/share/market-pair/signing/ed25519}" "$dist/appcast.xml"
echo "Checking write access to $repo with GitHub CLI…"
permission=$(gh api --hostname github.com "repos/$repo" --jq '.permissions.push')
[[ "$permission" == true ]] || fail "No write access. Run gh auth switch -h github.com and choose a maintainer account."
# Use the active gh session without changing the user's global Git settings.
git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push -u origin HEAD:refs/heads/main
[[ "$(gh api "repos/$repo/commits/main" --jq .sha)" == "$commit" ]] || fail "Remote commit verification failed."
if gh release view "$tag" -R "$repo" --json isDraft >/dev/null 2>&1; then
    echo "Checking existing release $tag without overwriting any files."
else
    gh release create "$tag" -R "$repo" --target "$commit" --latest \
        --title "Market Pair $version" --notes-file RELEASE.md \
        "$dist/Market-Pair.zip" "$dist/appcast.xml" "$dist/SHA256SUMS"
fi
[[ "$(gh api "repos/$repo/releases/latest" --jq .tag_name)" == "$tag" ]] || fail "The new release is not the latest public release."
[[ "$(gh api "repos/$repo/commits/$tag" --jq .sha)" == "$commit" ]] || fail "Tag does not match the published commit."
temp=$(mktemp -d .build/verify-upload.XXXXXX)
trap 'rm -rf "$temp"' EXIT
gh release download "$tag" --repo "$repo" -D "$temp" -p Market-Pair.zip -p appcast.xml -p SHA256SUMS
for file in Market-Pair.zip appcast.xml SHA256SUMS; do cmp "$temp/$file" "$dist/$file"; done
curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
    "https://github.com/$repo/releases/latest/download/appcast.xml" -o "$temp/live.xml"
cmp "$temp/live.xml" "$dist/appcast.xml"
printf '%s\n' "$commit" > "$dist/verified-commit"
echo "Verified https://github.com/$repo/releases/tag/$tag"
