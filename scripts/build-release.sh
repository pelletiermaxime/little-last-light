#!/usr/bin/env bash
# Build the 1.x edition locally. This script never uploads a build.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD
godot_bin=${GODOT_BIN:-godot}
if [[ ${RELEASE_KIND:-build-only} != build-only ]]; then
  echo "Free Edition release increments belong on main." >&2
  exit 2
fi

version=1.0.0-dev
windows_version=1.0.0.0
edition=Preview
if (( $# )); then
  if [[ $# != 2 || $1 != --alpha || ! ${2:-} =~ ^[1-9][0-9]{0,4}$ || $2 -gt 65535 ]]; then
    echo "Usage: bash scripts/build-release.sh [--alpha 1..65535]" >&2
    exit 2
  fi
  version=1.0.0-alpha.$2
  windows_version=1.0.0.$2
  edition=Alpha
fi

# Build in a clean copy. Never stamp the checkout or reuse a Free Edition export.
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/game" "$work/windows" "$work/linux" "$work/web"
git ls-files -z -- . ':!leaderboard' ':!launcher' ':!docs' ':!.github' |
  tar --null -T - -cf - | tar -xf - -C "$work/game"
cd "$work/game"
# Windows resource fields require numeric versions even for prereleases.
sed -i -E "s#^(application/(file_version|product_version))=.*#\\1=\"$windows_version\"#" export_presets.cfg
sed -i -E \
  -e "s/^config\\/version=.*/config\\/version=\"$version\"/" \
  -e "s/^config\\/name=.*/config\\/name=\"Little Last Light $edition\"/" \
  -e 's/^(api_url|dev_api_url|site_url)=.*/\1=""/' project.godot
# Fail closed if a project setting changes its name or format.
for setting in "config/version=\"$version\"" "config/name=\"Little Last Light $edition\"" \
               'api_url=""' 'dev_api_url=""' 'site_url=""'; do
  grep -Fxq "$setting" project.godot || { echo "Missing $setting" >&2; exit 1; }
done

"$godot_bin" --headless --editor --import
for check in tests/check_*.gd; do
  echo "Running $check"
  "$godot_bin" --headless --script "$check"
done
"$godot_bin" --headless --export-release Web "$work/web/index.html"
"$godot_bin" --headless --export-release Windows "$work/windows/little-last-light.exe"
"$godot_bin" --headless --export-release Linux "$work/linux/little-last-light.x86_64"
for file in web/index.{html,wasm,pck} windows/little-last-light.exe linux/little-last-light.x86_64; do
  test -s "$work/$file"
done
chmod +x "$work/linux/little-last-light.x86_64"
for platform in windows linux; do
  cp LICENSE.txt THIRD_PARTY_NOTICES.txt "$work/$platform/"
  printf '%s\n' "$version" > "$work/$platform/version.txt"
done

# Keep each run separate so a failed export cannot overwrite a tested build.
mkdir -p "$root/export/1.x"
touch "$root/export/.gdignore"
out=$(mktemp -d "$root/export/1.x/$version.XXXXXXXX")
mv "$work/windows" "$work/linux" "$out/"
echo "Desktop builds for $version: $out"
