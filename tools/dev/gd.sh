#!/usr/bin/env bash
# Godot không giao diện (import / test / script). Có khoá để hai tiến trình không cùng ghi .godot/.
# vd: gd.sh --import      gd.sh -s res://tests/run_tests.gd
source "$(dirname "$0")/env.sh"
mkdir -p "$ROOT/.tools"
exec flock -w 170 "$ROOT/.tools/godot.lock" timeout "${GD_TIMEOUT:-60}" "$GODOT" --headless --path "$ROOT" "$@"
