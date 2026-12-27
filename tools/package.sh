#!/bin/sh
# Builds build/MissedThat-<version>.zip from the committed files, and checks that it holds what players need.
# With "release" as first word it also refuses what may not be published. The second word is the tag.
set -eu
cd "$(dirname "$0")/.."
fail() { echo "FAIL  $1" >&2; exit 1; }
version=$(sed -n 's/^## Version: *//p' MissedThat/MissedThat_Vanilla.toc)
[ "$version" = "$(sed -n 's/^## Version: *//p' MissedThat/MissedThat_Camelot.toc)" ] || fail "the TOC files have different versions"
echo "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || fail "the version is not X.Y.Z: $version"
if [ "${1:-}" = release ]; then
    [ "${2:-}" = "v$version" ] || fail "the tag ${2:-(none)} is not v$version"
    ! grep -q "Release candidate" MissedThat/Libs/LibThatThat-1.0/Versions.lua || fail "LibThatThat is a release candidate"
    grep -A2 "^## $version$" CHANGELOG.md | grep -q . || fail "CHANGELOG.md has no section $version"
    ! grep -A2 "^## $version$" CHANGELOG.md | grep -q "Not released" || fail "CHANGELOG.md still says that $version is not released"
fi
zip=build/MissedThat-$version.zip
mkdir -p build; rm -f "$zip"
git archive --format=zip --output="$zip" --prefix=MissedThat/ --add-file=LICENSE --add-file=THIRD_PARTY.md HEAD:MissedThat
# Every file that a TOC names, and the license, must be in the package.
list=$(unzip -Z1 "$zip")
for toc in MissedThat/MissedThat_*.toc; do
    for f in $(grep -v '^#' "$toc" | tr -d '\r' | tr '\\' /); do echo "$list" | grep -qxF "MissedThat/$f" || fail "$f is not in the package"; done
done
for f in LICENSE THIRD_PARTY.md Media/icon.tga Libs/LibThatThat-1.0/LICENSE MissedThat_Vanilla.toc MissedThat_Camelot.toc; do
    echo "$list" | grep -qxF "MissedThat/$f" || fail "$f is not in the package"
done
! echo "$list" | grep -v '^MissedThat/' | grep -q . || fail "a file is outside the MissedThat folder"
echo "ok  $zip, $(echo "$list" | grep -vc '/$') files"
