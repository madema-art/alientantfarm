#!/usr/bin/env bash
set -euo pipefail
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
check() {
    timeout 240 godot --headless --path . "$@" 2>&1 | tee "$log"
    if grep -E '(SCRIPT )?ERROR:' "$log"; then exit 1; fi
}
check --import
check --script res://tests/migration.gd
grep -Fq "First Light migration passed" "$log"
check --script res://tests/civilization.gd
grep -Eq "Civilization .* 0 failed" "$log"
check --script res://tests/speech.gd
grep -Eq "Language .* 0 failed" "$log"
check --script res://tests/run.gd
grep -Eq "\b[1-9][0-9]* checks .* 0 failed" "$log"
check --max-fps 60 --script res://audio/check.gd
check -- --smoke
grep -Fq "Smoke checks passed" "$log"
check --script res://tests/player.gd
grep -Fq 'save/load passed' "$log"
