#!/usr/bin/env bash
# Godot render bằng GPU thật trên màn hình ảo (không bật cửa sổ trên desktop).
# vd: gd_gpu.sh res://scenes/main.tscn -- --shot=captures/a.png
source "$(dirname "$0")/env.sh"
mkdir -p "$ROOT/.tools" "$ROOT/captures"; touch "$ROOT/captures/.gdignore"
exec 9>"$ROOT/.tools/godot.lock"; flock -w 170 9 || exit 75
OUT="$(mktemp -p "$ROOT/.tools" out.XXXX)"; trap 'rm -f "$OUT" "$OUT.sh"' EXIT
# XWayland chứ không phải Wayland gốc: driver wayland của Godot bị ghìm 1 FPS trên màn hình ảo.
{ echo '#!/usr/bin/env bash'
  printf 'timeout -k 2 %q %q --path %q --display-driver x11 --disable-vsync --resolution %q' "${GD_TIMEOUT:-60}" "$GODOT" "$ROOT" "${W:-1920}x${H:-1080}"
  printf ' %q' "$@"; printf ' >%q 2>&1\n' "$OUT"
  echo "echo \"exit=\$?\" >> $(printf %q "$OUT")"; } > "$OUT.sh"
chmod +x "$OUT.sh"
timeout -k 2 $(( ${GD_TIMEOUT:-60} + 10 )) kwin_wayland --virtual --xwayland --no-lockscreen --no-global-shortcuts \
  --width "${W:-1920}" --height "${H:-1080}" --socket "wayland-ygg-$$" --exit-with-session "$OUT.sh" >"$ROOT/.tools/kwin.log" 2>&1 9>&-
cat "$OUT"; grep -q '^exit=0$' "$OUT"
