#!/usr/bin/env bash
# Package outside the checkout, after importing and validating the game.
set -euo pipefail
out="$(realpath -m "${1:?Provide an output directory}")"
mkdir -p "$out"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/aaf"
godot --version | grep '^4\.7\.2\.stable\.official\.ed1daf0bf'
bash distribution/setup.sh templates
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
game="$temp/game"
mkdir "$game"
godot --headless --path . --export-release 'Windows Desktop' "$game/AlienAntFarm.exe" 2>&1 | tee "$temp/export.log"
if grep -E '(SCRIPT )?ERROR:' "$temp/export.log"; then exit 1; fi
python3 distribution/verify.py "$game/AlienAntFarm.exe"
# Load the shipping pack with the corresponding native release runtime.
cp "$cache/linux-release" "$game/AlienAntFarm.x86_64"
timeout 90 "$game/AlienAntFarm.x86_64" --headless -- --smoke 2>&1 | tee "$temp/play.log"
if grep -E '(SCRIPT )?ERROR:' "$temp/play.log"; then exit 1; fi
grep -Fq "Smoke checks passed" "$temp/play.log"

mv "$game/AlienAntFarm.x86_64" "$temp/"
cp art/icon.ico "$game/AlienAntFarm.ico"
cp "$cache"/{LICENSE,COPYRIGHT}.txt art/*OFL*.txt "$game/"
cp distribution/windows/* "$game/"
version=$(sed -n 's/^config\/version="\([^"]*\)"/\1/p' project.godot)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
echo "$version" > "$game/version.txt"
# Only tag jobs produce candidates for automatic installation.
if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then
    [[ "$GITHUB_REF_NAME" == "v$version" && "$GITHUB_EVENT_NAME" == push ]]
    git rev-parse HEAD > "$game/stable.txt"
fi
sed -i 's/\r\?$/\r/' "$game/"*.bat
name=AlienAntFarm-Windows-x64.zip
(
    cd "$game"
    sha256sum -- * > checksums.sha256
    zip -q "$temp/$name" -- *
)
mv "$temp/$name" "$out/$name"
(cd "$out" && sha256sum "$name" | tee "$name.sha256")
