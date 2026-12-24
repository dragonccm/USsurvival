#!/usr/bin/env bash
# Chạy mọi test song song (chỉ đọc dự án nên không cần khoá); lỗi thì trả mã khác 0.
cd "$(dirname "$0")/../.." || exit 1
source tools/dev/env.sh
tools/dev/gd.sh --import >/dev/null 2>&1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
for t in tests/test_*.gd; do
  # test_player mô phỏng vật lý nên chạy nhanh hơn thời gian thực được; test_world phải chờ luồng thật.
  fixed=(); [ "$t" = tests/test_player.gd ] && fixed=(--fixed-fps 60)
  ( timeout 100 "$GODOT" --headless --path "$ROOT" "${fixed[@]}" -s "res://$t" >"$TMP/$(basename "$t")" 2>&1
    echo $? >"$TMP/$(basename "$t").rc" ) &
done
wait
rc=0
for t in tests/test_*.gd; do
  o="$TMP/$(basename "$t")"; bad=0
  [ "$(cat "$o.rc")" = 0 ] || bad=1
  grep -qE 'SCRIPT ERROR|SHADER ERROR|Parse Error|FAIL ' "$o" && bad=1
  if [ $bad = 1 ]; then rc=1; echo "HỎNG $t"; cat "$o"; else echo "ĐẠT  $t"; fi
done
exit $rc
