#!/usr/bin/env bash
# Chơi game trên màn hình thật.
source "$(dirname "$0")/env.sh"
exec "$GODOT" --path "$ROOT" "$@"
