#!/usr/bin/env bash
# Only for an explicitly authorized release to the private Windows test channel.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=pelletiermaxime/little-last-light-alpha
if [[ $# != 2 || ! $1 =~ ^[1-9][0-9]{0,4}$ || $1 -gt 65535 || -z $2 ]]; then
  echo 'Usage: bash launcher/publish-alpha.sh NUMBER "Release notes"' >&2
  exit 2
fi
tag="v1.0.0-alpha.$1"
out="export/launcher-alpha/$1"
setup="$out/little-last-light-alpha-setup-windows-x86_64.exe"
game="$out/little-last-light-windows-x86_64.zip"
test -s "$setup"
[[ $(unzip -p "$game" version.txt) == "${tag#v}" ]] || exit 1
[[ $(gh api --hostname github.com "repos/$repo" --jq '.visibility') == private ]] || {
  echo "Cannot confirm private repository. Nothing uploaded." >&2
  exit 1
}
latest=$(gh api --hostname github.com "repos/$repo/releases" --jq '[.[] | select(.draft == false) | .tag_name | capture("^v1[.]0[.]0-alpha[.](?<n>[0-9]+)$").n | tonumber] | max // 0')
[[ $latest =~ ^[0-9]+$ && $1 -gt $latest ]] || { echo "Choose a newer alpha number." >&2; exit 1; }
gh release create "$tag" --repo "github.com/$repo" --latest \
  --title "Little Last Light · Private Alpha $1" --notes "$2" "$setup" "$game"
