#!/bin/sh
# Launch each scene-tree test without a window, audio device or editor.
set -eu
cd "$(dirname "$0")/.."
logs=$(mktemp -d "${TMPDIR:-/tmp}/apex-tests.XXXXXXXX")
printf 'Headless test logs in %s\n' "$logs"
count=0
for file in tests/*.gd; do
    name=$(basename "$file" .gd)
    output="$logs/$name.txt"
    status=0
    godot --headless --audio-driver Dummy --path . --log-file "$logs/$name.log" \
        --script "res://$file" >"$output" 2>&1 || status=$?
    # A script exception can leave the engine with a zero exit code.
    if [ "$status" -ne 0 ] || grep -Eq '(^| )ERROR:|^FAILED' "$output"; then
        cat "$output"
        printf 'Failed %s\n' "$file" >&2
        exit 1
    fi
    printf 'Passed %s\n' "$file"
    count=$((count + 1))
done
printf 'All %d headless tests passed.\n' "$count"
