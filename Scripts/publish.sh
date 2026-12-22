#!/bin/bash
# Publish exactly the committed main branch and the verified, prebuilt assets.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin" GH_HOST=github.com
repo=kungbi/market-time-vim
target="https://github.com/$repo.git"
version=$(plutil -extract CFBundleShortVersionString raw -o - Support/App.plist)
tag="v$version"
dist=.build/release
fail() { echo "$*" >&2; exit 1; }
[[ $# == 0 ]] || fail "Use ./Scripts/verify.sh for an offline check, or ./Scripts/publish.sh to publish."
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || fail "Invalid release version."
command -v gh >/dev/null || fail "Install GitHub CLI and run gh auth login."
[[ "$(git branch --show-current)" == main && "$(git remote get-url --push origin)" == "$target" ]] \
    || fail "Expected main and origin $target"
[[ -f "$dist/appcast.xml" && -f "$dist/Market-Pair.zip" ]] || fail "Run ./Scripts/package.sh first."
commit=$(git rev-parse HEAD)
./Scripts/verify.sh
echo "Checking write access to $repo with GitHub CLI…"
permission=$(gh api "repos/$repo" --jq 'if .private then "private" else .permissions.push end')
[[ "$permission" != private ]] || fail "Sparkle requires public access to this feed."
[[ "$permission" == true ]] || fail "No write access. Run gh auth switch -h github.com and choose a maintainer account."
# A failed read must never be interpreted as a missing release. Check drafts
# before pushing anything, even on a retry after an interrupted upload.
existing=$(gh api --paginate "repos/$repo/releases?per_page=100" \
    --jq ".[] | select(.tag_name == \"$tag\") | if .draft then \"draft\" else \"published\" end")
if [[ "$existing" == published ]]; then
    echo "Verifying existing release $tag without changing GitHub."
else
    [[ -z "$existing" ]] || fail "Check the existing draft for $tag on GitHub before retrying."
    # Keep Git credentials and configuration local to these commands.
    git_auth=(git -c credential.helper= -c 'credential.helper=!gh auth git-credential')
    remote_tag=$("${git_auth[@]}" ls-remote "$target" "refs/tags/$tag")
    [[ -z "$remote_tag" ]] || fail "Tag $tag already exists. Inspect it before publishing."
    [[ "$(git rev-parse HEAD)" == "$commit" ]] || fail "HEAD changed during verification."
    "${git_auth[@]}" push origin "$commit:refs/heads/main"
    [[ "$(gh api "repos/$repo/commits/main" --jq .sha)" == "$commit" ]] || fail "Remote commit verification failed."
    gh release create "$tag" -R "$repo" --target "$commit" --latest \
        --title "Market Time Vim $version" --notes-file RELEASE.md \
        "$dist/Market-Pair.zip" "$dist/appcast.xml" "$dist/SHA256SUMS"
fi
[[ "$(gh api "repos/$repo/releases/latest" --jq .tag_name)" == "$tag" ]] || fail "The new release is not the latest public release."
[[ "$(gh api "repos/$repo/commits/$tag" --jq .sha)" == "$commit" ]] || fail "Tag does not match the published commit."
temp=$(mktemp -d .build/verify-upload.XXXXXX)
trap 'rm -rf "$temp"' EXIT
gh release download "$tag" --repo "$repo" -D "$temp" -p Market-Pair.zip -p appcast.xml -p SHA256SUMS
for file in Market-Pair.zip appcast.xml SHA256SUMS; do cmp "$temp/$file" "$dist/$file"; done
public="https://github.com/$repo/releases"
for path in latest/download/appcast.xml "download/$tag/Market-Pair.zip"; do
    curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
        "$public/$path" -o "$temp/public"
    cmp "$temp/public" "$dist/${path##*/}" || fail "Public download differs. Retry to verify again."
done
printf '%s\n' "$commit" > "$dist/verified-commit"
echo "Verified https://github.com/$repo/releases/tag/$tag"
