# Yggdrasil: Einherjar

Game sinh tồn thế giới mở thần thoại Bắc Âu, Godot 4.8 (Forward+), asset dựng bằng Blender 5.3.

## Chạy
| Lệnh | Việc |
|---|---|
| `tools/dev/play.sh` | Chơi |
| `tools/dev/test.sh` | Chạy mọi test (khoảng 1 phút; test_saga chơi trọn chuỗi nhiệm vụ) |
| `tools/dev/gd_gpu.sh res://scenes/main.tscn -- --bench=12 --preset=medium` | Đo FPS trên màn hình ảo, không bật cửa sổ |
| `tools/dev/gd_gpu.sh res://scenes/main.tscn -- --shot=captures/a.png --time=23 --weather=storm` | Chụp ảnh |
| `tools/dev/blender_mcp.sh` (`--gui` để có viewport) | Mở cầu nối Blender MCP ở 127.0.0.1:9876 |

Đường dẫn Godot và Blender nằm trong `tools/dev/env.sh`. `play.sh` cũng nhận `-- --seed=N --time=H --weather=clear|overcast|fog|storm|blizzard`.

## Điều khiển
WASD đi, Shift nước rút, Space nhảy, Q né lộn, chuột trái vung rìu (bấm nối thành 3 nhát), chuột phải đỡ (giơ đúng lúc đòn tới là đỡ chuẩn, làm quái choáng).
1 Tia sét, 2 Cầu lửa, 3 Khiên phép, 4 Gọi sói băng, R và F là hai phép học từ saga. 5-9 ăn uống, mỗi lúc ba món. E tương tác, C bảng chế tạo, X vòng chọn đồ nghề, B xây nhà, Tab túi đồ, Esc tạm dừng, F3 số đo, F4 mức đồ hoạ.
Giữ chuột phải khi cầm xẻng để đắp đất thay vì đào; xẻng đào lấy đất, sét đánh trúng đất để lại vết cháy lan theo cỏ khô.

Đêm xuống Draugr trồi lên quanh bạn; ánh bếp lửa xua chúng, trừ khi bạn đánh trước. Ngã xuống thì tỉnh lại ở trại.

## Saga
1. Tới bia rune trong đền cổ, nghe völva.
2. Chặt cây, đập đá: 36 gỗ, 18 đá.
3. Bấm B dựng nhà: 4 sàn, 6 vách, 4 mái, 1 bếp. Rồi ngồi nghỉ bên bếp dưới mái của mình.
4. Theo ba cột sáng, hạ lính gác, nhận rune Kenaz, Isa, Thurisaz. Đủ ba thì học Gungnir (R).
5. Đặt rune lên tế đàn băng, hạ Hrímnir, nhận trái tim và học Fimbulvetr (F).
6. Mang trái tim về bia rune: tán Yggdrasil bừng sáng, từ đó đêm nào cũng có cực quang. Sau đó chơi tự do, muốn gọi lại Hrímnir thì tới tế đàn.

La bàn phía trên chỉ nơi cần tới và nhà. Game tự lưu mỗi phút, khi tạm dừng, khi thoát và khi sang khúc mới. Esc, "Bắt đầu saga mới" để chơi lại; bản cũ giữ dưới tên `.old`, `.old2`...

## Thử nhanh một cảnh
Thêm sau `--` của lệnh chụp hoặc đo: `--act=idle|run|combo|block|eat|cast0..3|battle`, `--foe=draugr,skeleton_archer --range=6`, `--camp`, `--die=200`. Saga: `--step=runes`, `--shrine=0|1|2`, `--volva --speak`, `--crown=12`, `--saga --save=/tmp/x.json`. Xem đầu `src/dev/autopilot.gd` và `src/dev/saga_pilot.gd`.

## Dựng lại asset
```
source tools/dev/env.sh
"$BLENDER" --background --factory-startup --python-exit-code 1 --python tools/blender/build_all.py -- [tên]
tools/dev/gd.sh --import
```

Riêng nhân vật chính (`-- viking`) mất khoảng 75 giây; nguồn nằm trong `tools/vendor/quaternius` (hero, UAL1, UAL2).

## Nhạc
Mỗi tâm trạng một file trong `data/music/moods`; thêm `--music` khi chạy để in lúc đổi nhạc. Âm lượng: Esc, thanh "Nhạc nền".

## Cấu trúc
- `src/core` trạng thái thế giới (thuần dữ liệu), thời tiết, đồ hoạ; `src/world` đảo, chunk, trời, biển; `src/player`, `src/ui`
- `src/combat` luật trúng đòn và trạng thái, `src/creatures` quái và AI, `src/magic` phép, `src/survival` ăn uống, ấm, ướt, `src/camp` trại, `src/harvest` chặt cây, `src/building` dựng nhà, `src/boss` Hrímnir, `src/audio` nhạc nền theo cảnh, `src/saga` chuỗi nhiệm vụ (lời văn ở `data/saga`)
- `src/nature` đào đắp (`Digger`/`DugSoil`), vết đất và cháy (`GroundMarks`/`ScorchMap`), gợn nước và cỏ bị đè (`GpuField`); `src/crafting` chế tạo, đồ nghề, đồ mặc; `src/wildlife` thú rừng và chim thú nền
- `src/data` lớp Resource, `data/**/*.tres` số liệu cân bằng: thêm thời tiết, vùng đất, món ăn, phép, quái ở đây
- `docs/CONTRACTS.md` giao diện giữa các mô-đun và ngân sách hiệu năng

## Thú rừng và đo hiệu năng
- Cảnh dựng nhanh: `--animal=deer,stag|wolf|fox|bull --range=N --side=N`, `--birds`, `--closeup=N`, `--hitch`.
- `--bench=6 --why` in các khung hình chậm nhất kèm thứ đang chạy; `--without=wildlife,air` tắt từng hệ thống để so.
- Hoạt ảnh di chuyển và mẫu động vật gốc của Quaternius (CC0), xem `CREDITS.md`.
- `--tour=THƯ_MỤC` chụp 10 chỗ cố định, in phần trăm khung hình là trời và là đất trơ. Mục tiêu: đất trơ trung bình ≤ 25%.
