#!/usr/bin/env bash
# Mở cầu nối Blender MCP ở 127.0.0.1:9876. Thêm --gui để có viewport (cần cho công cụ chụp cửa sổ).
source "$(dirname "$0")/env.sh"
if [ "$1" = "--gui" ]; then exec "$BLENDER" --online-mode --python-expr "import bpy; bpy.ops.preferences.addon_show(module='bl_ext.user_default.mcp')"; fi
exec "$BLENDER" --background --online-mode --command blender_mcp
