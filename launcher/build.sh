#!/usr/bin/env bash
# Build on Linux, with the release templates matching the installed Godot.
set -euo pipefail
cd "$(dirname "$0")/.."
platform=${1:-linux}
case "$platform" in
  # Use Linux's native resolver, including systemd-resolved through NSS.
  linux) preset=Linux; ext=; flags='-s -w'; cgo=1 ;;
  windows) preset=Windows; ext=.exe; flags='-s -w -H=windowsgui'; cgo=0 ;;
  *) echo "Choose linux or windows" >&2; exit 2 ;;
esac
godot_bin=${GODOT_BIN:-godot}
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
app="Little Last Light"
channel=launcher
nsis=()
if [[ $# -gt 1 ]]; then
  if [[ "$platform" != windows || $# != 4 || $2 != --alpha || ! $3 =~ ^[1-9][0-9]{0,4}$ || $3 -gt 65535 ]]; then
    echo "Usage: bash launcher/build.sh windows --alpha NUMBER PATH_TO_WINDOWS_BUILD" >&2
    exit 2
  fi
  app+=" Alpha"
  channel="launcher-alpha/$3"
  game=$(realpath "$4")
  [[ $(<"$game/version.txt") == "1.0.0-alpha.$3" ]] || { echo "Wrong alpha build" >&2; exit 1; }
  bundle="$work/little-last-light-windows-x86_64.zip"
  (cd "$game" && zip -q "$bundle" little-last-light.exe LICENSE.txt THIRD_PARTY_NOTICES.txt version.txt)
  unzip -tq "$bundle"
  flags+=" -X main.seedHash=$(sha256sum "$bundle" | cut -d' ' -f1)"
  nsis=(-DALPHA -DBUNDLE="$bundle")
fi
out="$PWD/export/$channel/$platform"
mkdir -p "$out" "$work/ui"
touch export/.gdignore
# The isolated project never imports the game's scenes, scripts or saves.
cp -R launcher/ui/. "$work/ui/"
cp art/lantern.svg art/lantern.ico art/glow.svg "$work/ui/"
cp art/refuge.png "$work/ui/forest.png"
version=$(awk -F'"' '/^config\/version=/{print $2}' project.godot)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ ${#nsis[@]} != 0 ]]; then
  version="1.0.$3"
  flags+=" -X main.launcherTag=v1.0.0-alpha.$3"
  sed -i "s/^config\/name=.*/config\/name=\"$app Launcher\"/" "$work/ui/project.godot"
  sed -i "s/Little Last Light/$app/g" "$work/ui/export_presets.cfg"
else
  flags+=" -X main.launcherTag=v$version"
fi
if [[ "$platform" == windows && -n "${WINDOWS_TEMPLATE:-}" ]]; then
  cp "$WINDOWS_TEMPLATE" "$work/template.exe"
  printf '\ncustom_template/release="%s/template.exe"\n' "$work" >> "$work/ui/export_presets.cfg"
fi
(cd launcher/updater && CGO_ENABLED="$cgo" GOARCH=amd64 GOOS="$platform" go build -trimpath -ldflags "$flags" -o "$work/keeper$ext" .)
"$godot_bin" --headless --quiet --path "$work/ui" --editor --import
"$godot_bin" --headless --quiet --path "$work/ui" --export-release "$preset" "$work/$app$ext"
test -s "$work/$app$ext"
mv "$work/keeper$ext" "$work/$app$ext" "$out/"
cp LICENSE.txt THIRD_PARTY_NOTICES.txt launcher/GO-LICENSE.txt art/lantern.svg "$out/"
# Package only these files so a developer's checkout path stays local.
files=("$app$ext" "keeper$ext" LICENSE.txt THIRD_PARTY_NOTICES.txt GO-LICENSE.txt lantern.svg)
name="little-last-light-launcher-$platform-x86_64"
if [[ "$platform" == windows ]]; then
  package="$name.zip"
  (cd "$out" && zip -q "$work/$package" "${files[@]}")
  unzip -tq "$work/$package"
  setup=little-last-light-setup-windows-x86_64.exe
  if [[ -n ${bundle:-} ]]; then
    setup=little-last-light-alpha-setup-windows-x86_64.exe
  fi
  makensis -V2 -WX "${nsis[@]}" -DOUT="$work" -DICON="$PWD/art/lantern.ico" launcher/windows/shortcuts.nsi
  makensis -V2 -WX "${nsis[@]}" -DOUT="$work" -DICON="$PWD/art/lantern.ico" -DSOURCE="$out" \
    -DVERSION="$version" -DSETUP="$work/$setup" launcher/windows/setup.nsi
  mv "$work/$setup" "$out/../$setup"
  if [[ -n ${bundle:-} ]]; then
    mv "$bundle" "$out/../"
  fi
  echo "Built export/$channel/$setup"
else
  package="$name.tar.gz"
  tar -czf "$work/$package" -C "$out" "${files[@]}"
fi
mv "$work/$package" "$out/../$package"
echo "Built export/$channel/$package"
