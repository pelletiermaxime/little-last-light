#!/usr/bin/env bash
# Per-user installation. Game versions and saves live outside this folder.
set -euo pipefail
cd "$(dirname "$0")/.."
src="$PWD/export/launcher/linux"
dest="$HOME/.local/opt/little-last-light-launcher"
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
entry="$apps/io.github.pelletiermaxime.little-last-light.desktop"
if [[ ! -x "$src/Little Last Light" || ! -x "$src/keeper" ]]; then
  echo "Build the launcher first with bash launcher/build.sh linux." >&2
  exit 1
fi
mkdir -p "$dest" "$apps"
for file in 'Little Last Light' keeper; do
  install -m 755 "$src/$file" "$dest/$file.new"
  mv "$dest/$file.new" "$dest/$file"
done
install -m 644 "$src/"{lantern.svg,LICENSE.txt,GO-LICENSE.txt,THIRD_PARTY_NOTICES.txt} "$dest/"
printf '%s\n' "$PWD" > "$dest/development.txt"
cat > "$entry" <<EOF
[Desktop Entry]
Type=Application
Name=Little Last Light
Comment=Update and play Little Last Light
Exec="$dest/Little Last Light"
Icon=$dest/lantern.svg
Terminal=false
Categories=Game;StrategyGame;
Keywords=Lantern;Launcher;
EOF
if command -v desktop-file-validate >/dev/null; then
  desktop-file-validate "$entry"
fi
echo "Installed $entry"
