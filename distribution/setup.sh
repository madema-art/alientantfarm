#!/usr/bin/env bash
# Run from the repository root. The editor and templates share an XDG data root.
set -euo pipefail
cache="${XDG_CACHE_HOME:-$HOME/.cache}/aaf"
mkdir -p "$cache"
fetch() {
    local path="$cache/$1" url="$2" sha="$3"
    if [[ ! -f "$path" ]] || ! echo "$sha  $path" | sha256sum -c --status; then
        curl --fail --show-error --silent --location --retry 3 --proto '=https' "$url" -o "$path.part"
        echo "$sha  $path.part" | sha256sum -c -
        mv "$path.part" "$path"
    fi
}

release=https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable
source=https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable
case "${1:-}" in
    editor)
        fetch linux.zip "${release}_linux.x86_64.zip" cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
        unzip -p "$cache/linux.zip" Godot_v4.7.2-stable_linux.x86_64 > "$cache/godot"
        chmod +x "$cache/godot"
        ;;
    templates)
        fetch templates.tpz "${release}_export_templates.tpz" f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011
        fetch LICENSE.txt "$source/LICENSE.txt" b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80
        fetch COPYRIGHT.txt "$source/COPYRIGHT.txt" cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d
        data="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
        mkdir -p "$data"
        unzip -p "$cache/templates.tpz" templates/windows_release_x86_64.exe > "$data/windows_release_x86_64.exe"
        unzip -p "$cache/templates.tpz" templates/linux_release.x86_64 > "$cache/linux-release"
        chmod +x "$cache/linux-release"
        ;;
    *) echo 'Usage: bash distribution/setup.sh editor|templates' >&2; exit 2 ;;
esac
