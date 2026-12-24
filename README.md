# Yggdrasil: Einherjar

**Game sinh tồn thế giới mở thần thoại Bắc Âu** — dựng bằng **Godot 4.8 (Forward+)**, tài nguyên 3D dựng lại bằng **Blender 5.3**, chơi hoàn toàn ngoại tuyến.

[![Godot Engine](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org)
[![Renderer](https://img.shields.io/badge/Renderer-Forward%2B-3A7D5C)](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
[![Blender](https://img.shields.io/badge/Asset%20pipeline-Blender%205.3-E87D0D?logo=blender&logoColor=white)](https://www.blender.org)

![Gameplay Yggdrasil: Einherjar](docs/screenshots/hero.webp)

> Bạn là Einherjar tỉnh lại giữa trảng cổ của Midgard: dựng trại, chặt cây đẽo đá, chế đồ nghề, xây nhà trú đêm, đuổi theo ánh rune và hạ Jötunn Hrímnir trước khi bóng tối nuốt mất tán Yggdrasil.

## Mục lục

- [Điểm nổi bật](#điểm-nổi-bật)
- [Thư viện ảnh](#thư-viện-ảnh)
- [Chạy nhanh](#chạy-nhanh)
- [Điều khiển](#điều-khiển)
- [Vòng chơi và Saga](#vòng-chơi-và-saga)
- [Hệ thống đã có](#hệ-thống-đã-có)
- [Thử nhanh, chụp ảnh và đo hiệu năng](#thử-nhanh-chụp-ảnh-và-đo-hiệu-năng)
- [Kiểm thử](#kiểm-thử)
- [Dựng lại asset](#dựng-lại-asset)
- [Nhạc và âm thanh](#nhạc-và-âm-thanh)
- [Cấu trúc dự án](#cấu-trúc-dự-án)
- [Tiến độ](#tiến-độ)
- [Tài liệu và ghi công](#tài-liệu-và-ghi-công)

## Điểm nổi bật

- **Midgard mở theo seed** — đảo, tàn tích đền, trảng trại, rừng thông, đầm Myrkmýrr và rìa sa mạc Múspell; 8 biome, thời tiết động, chu kỳ ngày đêm và cực quang.
- **Chiến đấu cảm giác soulslike** — đòn nối 3 nhát, đỡ/đỡ chuẩn làm choáng, thể lực, né lộn, phép nguyên tố, gọi sói băng và trận boss Hrímnir nhiều pha.
- **Sinh tồn gọn nhưng sâu** — ấm/ướt/nghỉ ngơi, nấu ăn, ba món hiệu lực cùng lúc, bếp lửa xua Draugr ban đêm, tự lưu và hồi sinh tại trại.
- **Chế tạo và xây dựng** — 29 công thức, 5 trạm + tay không, 8 đồ nghề, 6 trang bị, 27 mảnh cấu kiện; nhà phải có mái che, độ vững và chỗ ngủ.
- **Thế giới phản ứng** — xẻng đào/đắp đất, đất lở, rễ cây và chân nhà giữ đất, vết cháy lan theo cỏ khô, gợn sóng nước, cỏ rạp dưới chân.
- **Hệ sinh thái sống** — 18 loài thú, 15 kiểu bầy săn mồi/đàn hiền, chim đậu và bướm bay; thú cho thịt, da, cá, tuyến độc, máu troll và bụi hồn.
- **Giao diện tiếng Việt hoàn chỉnh** — túi đồ 3 cột, bảng chế tạo, vòng chọn đồ nghề, biểu tượng riêng cho từng món, HUD tự nhường chỗ.

## Thư viện ảnh

| Túi hành trang | Bếp và bàn thợ | Vòng chọn đồ nghề |
|---|---|---|
| [![Túi hành trang](docs/screenshots/satchel.webp)](docs/screenshots/satchel.webp) | [![Bảng chế tạo](docs/screenshots/craft.webp)](docs/screenshots/craft.webp) | [![Vòng chọn đồ nghề](docs/screenshots/tools.webp)](docs/screenshots/tools.webp) |

## Chạy nhanh

**Yêu cầu:** Linux với X11/Wayland, Godot **4.8** (Forward+/Vulkan). Blender **5.3** chỉ cần khi dựng lại model. Đường dẫn công cụ nằm trong `tools/dev/env.sh` — sửa biến `GODOT`, `BLENDER` nếu cài ở chỗ khác.

| Lệnh | Việc |
|---|---|
| `tools/dev/play.sh` | Chơi trực tiếp từ mã nguồn |
| `tools/dev/test.sh` | Chạy toàn bộ bộ kiểm thử headless |
| `tools/dev/gd.sh --import` | Import lại tài nguyên Godot |
| `tools/dev/gd_gpu.sh res://scenes/main.tscn -- --bench=12 --preset=medium` | Đo FPS trên màn hình ảo |
| `tools/dev/gd_gpu.sh res://scenes/main.tscn -- --shot=captures/a.png --time=23 --weather=storm` | Chụp ảnh cảnh thật |
| `tools/dev/blender_mcp.sh` (`--gui` để có viewport) | Mở cầu nối Blender MCP tại `127.0.0.1:9876` |

`play.sh` nhận thêm tham số sau `--`: `--seed=N --time=H --weather=clear|overcast|fog|storm|blizzard`.

> Hiện game chạy từ mã nguồn; chưa có bản export `.exe`/`.pck` đóng gói sẵn. Kho mã khá nặng vì chứa cả pack nguồn âm thanh, nhân vật và bản starter kit cũ.

## Điều khiển

| Phím | Hành động |
|---|---|
| `W A S D` | Di chuyển |
| `Shift` / `Ctrl` | Chạy nước rút / đi bộ |
| `Space` | Nhảy (có nhảy đôi khi học được) |
| `Q` | Né lộn (tốn thể lực) |
| Chuột trái | Vung vũ khí; xẻng đào đất |
| Chuột phải | Đỡ/đỡ chuẩn; **giữ khi cầm xẻng để đắp đất** |
| `1` – `4` | Bốn phép cơ bản: tia sét, cầu lửa, khiên phép, gọi sói băng |
| `R` / `F` | Hai phép học từ saga: Gungnir, Fimbulvetr |
| `5` – `9` | Ăn/uống món trên thắt lưng |
| `E` | Tương tác, nhặt đồ, đọc bia rune, mở bếp/trạm |
| `C` | Bảng chế tạo |
| `X` | Vòng chọn đồ nghề (giữ để mở, nhả để cầm) |
| `B` | Vào/chế độ xây nhà |
| `Tab` | Túi hành trang |
| `Esc` | Tạm dừng / đóng bảng đang mở |
| `F3` / `F4` | Bảng số đo / đổi mức đồ họa |
| Con lăn chuột | Thu/phóng camera |

## Vòng chơi và Saga

1. **Tiếng gọi của völva** — tìm bia rune trong đền cổ và nghe lời tiên tri.
2. **Gom vật liệu** — chặt cây, đập đá: 36 gỗ, 18 đá.
3. **Dựng nhà** — `B` dựng 4 sàn, 6 vách, 4 mái và 1 bếp; ngồi nghỉ bên bếp dưới mái của mình.
4. **Ba cột sáng** — hạ lính gác ở ba bia rune, nhận Kenaz, Isa, Thurisaz; đủ ba thì học Gungnir (`R`).
5. **Tế đàn băng** — đặt rune lên tế đàn, hạ Hrímnir, nhận trái tim Jötunn và học Fimbulvetr (`F`).
6. **Tán Yggdrasil bừng sáng** — mang trái tim về bia rune; từ đó đêm nào cũng có cực quang. Sau đó chơi tự do, muốn đấu lại Hrímnir thì quay lại tế đàn.

La bàn phía trên chỉ nơi cần tới và nhà. Game tự lưu mỗi phút, khi tạm dừng, khi thoát và khi sang khúc mới; bản cũ được giữ dưới đuôi `.old`, `.old2`, `.old3`...

## Hệ thống đã có

### Thế giới và thiên nhiên

- **Ba vùng đất Midgard:** đảo gốc, đầm Myrkmýrr và rìa Múspell (thảo nguyên khô, cồn cát, ốc đảo, đất than hồng) với 8 biome trong `data/biomes`.
- **Thời tiết và bầu trời:** nắng, u ám, sương muối, bão, bão tuyết; mưa làm ướt, sấm sét đánh vào đất để lại vết cháy lan theo cỏ khô.
- **Đất thật:** đào/đắp bằng xẻng, đất sở, giới hạn độ sâu/đắp, khoá quanh chân nhà và rễ cây; dấu đào, vết cháy và tàn lửa lưu vào file lưu.
- **Mặt nước và thảm cỏ:** gợn sóng khi bơi/lội, cỏ rạp theo bước chân và tự hồi.

### Thú rừng

- 18 loài thú đất liền (hươu, nai, sói, cáo, gấu, nai sừng tấm, bò, ngựa hoang, dê, thỏ, sóc, cáo cát, lạc đà, linh dương...).
- 15 kiểu bầy: đàn hiền gặm cỏ, đàn sói săn mồi, bầy lợn rừng, cáo đơn độc, rái cá ven sông, bầy chim nền và bướm.
- Thú rơi vật liệu theo loài: thịt, da, cá tươi, tuyến độc, máu troll, bụi hồn.

### Chế tạo, đồ nghề và đồ mặc

| Trạm | Chuyên làm |
|---|---|
| Tay không | Xẻng, đuốc, dây thừng, mũi tên, than củi, một số món ăn |
| Bàn thợ (`workbench`) | Cuốc chim, cung, giáo, mũi tên lông, đồ nghề sắt |
| Lò rèn (`forge`) | Thỏi sắt, rìu/kiếm sắt, giáp sắt, mũ sắt, bùa lửa |
| Giá thuộc da (`tannery`) | Da thuộc, giáp da, áo choàng sói, ủng đầm lầy |
| Bếp lửa (`hearth`) | Thịt/cá nướng, súp, hầm thợ săn, bánh quả rừng |
| Vạc nấu (`cauldron`) | Thuốc hồi máu, giải độc, ấm máu, thuốc mắt cú |

- **8 đồ nghề:** rìu khởi đầu, rìu sắt, xẻng đá, cuốc chim, giáo săn, cung săn, đuốc cầm tay, kiếm sắt.
- **6 trang bị:** áo choàng sói, giáp da, giáp vai sắt, mũ sắt, ủng đầm lầy, bùa tàn lửa.
- **Vật liệu có nguồn rõ:** gỗ/đá/nhựa/xương từ cây đá và quái; sợi/quả/lông từ cây bụi; đất/sét/quặng/than hồng từ xẻng và đá núi lửa; da/thịt/cá/tuyến độc/máu troll từ thú.

### Giao diện

- **Túi hành trang (`Tab`)** chia 3 cột: vật liệu, đồ nghề & đồ mặc, thức ăn; hàng vật sử thi ở dưới; tự ẩn bảng phím, thanh hành động và nhiệm vụ khi mở.
- **Bảng chế tạo (`C`)** có 6 nhóm công thức, tìm trạm gần, xếp mẻ ở trạm và lấy đồ chín.
- **Vòng đồ nghề (`X`)** hiện mọi món đang có quanh vòng tròn; nhả phím để cầm món đang trỏ.
- **Biểu tượng riêng** cho toàn bộ vật phẩm, món ăn và đồ nghề, vẽ thủ tục trong `src/ui/norse_icons.gd` để không cần thêm texture.

## Thử nhanh, chụp ảnh và đo hiệu năng

Thêm sau `--` của `play.sh` hoặc `gd_gpu.sh`:

| Tham số | Tác dụng |
|---|---|
| `--shot=đường_dẫn.png --wait=GIÂY` | Chụp ảnh sau khi thế giới ổn định |
| `--time=H --weather=clear\|overcast\|fog\|storm\|blizzard` | Đặt giờ, thời tiết |
| `--act=idle\|run\|sprint\|dodge\|jump\|attack\|combo\|block\|eat\|cast0..3\|battle` | Cho nhân vật tự làm hành động |
| `--foe=draugr,skeleton_archer --range=6` | Gọi quái trước mặt |
| `--camp` / `--rune` / `--die=200` | Đứng trước trại / tới bia rune / chết và hồi sinh |
| `--harvest=pine_b --blows=N` | Chặt cây thật, tuỳ loại cây/đá/gỗ |
| `--satchel` | Mở túi đồ với đồ mẫu để chụp |
| `--house` / `--ghost=wall` / `--door` | Dựng nhà mẫu / xây thử / mở cửa |
| `--animal=deer,stag --birds --closeup=N` | Gọi thú/chim để chụp gần |
| `--bench=12 --why --without=wildlife,air` | Đo FPS và in khung hình chậm nhất |
| `--tour=THƯ_MỤC` | Chụp 10 chỗ cố định, đo tỷ lệ trời và đất trơ |
| `--step=runes`, `--shrine=0..2`, `--saga --save=/tmp/x.json` | Chạy nhanh các mốc saga |

Xem đầy đủ đầu file `src/dev/autopilot.gd`, `src/dev/pilot_harvest.gd`, `src/dev/pilot_build.gd`, `src/dev/saga_pilot.gd` và `src/dev/boss_pilot.gd`.

## Kiểm thử

```bash
tools/dev/test.sh
```

Bộ kiểm thử chạy headless trên thế giới thật, gồm 13 nhóm: scatter, guards, harvest, wildlife, building, survival, combat, player, audio, boss, creatures, magic và saga. Kết quả gần nhất và việc còn lại được ghi trong [`docs/CUU_GIOI.md`](docs/CUU_GIOI.md).

## Dựng lại asset

```bash
source tools/dev/env.sh
"$BLENDER" --background --factory-startup --python-exit-code 1 --python tools/blender/build_all.py -- [tên]
tools/dev/gd.sh --import
```

Riêng nhân vật chính (`-- viking`) mất khoảng 75 giây; nguồn nhân vật và animation nằm trong `tools/vendor/quaternius` (hero, UAL1, UAL2).

## Nhạc và âm thanh

Mỗi tâm trạng có một file trong `data/music/moods`; thêm `--music` khi chạy để in lúc đổi nhạc. Thanh âm lượng nằm trong menu `Esc` → **Nhạc nền**. Pack nguồn nằm ở `10 Ambient Tracks Music Pack`.

## Cấu trúc dự án

```text
.
├── project.godot             # Godot 4.8, Forward+, Jolt, autoload Events/Graphics
├── scenes/                   # main, player, hud, world và các scene dev
├── src/
│   ├── core/                 # Main, WorldState, Events, weather, graphics
│   ├── world/                # island generator, chunk streamer, trời, biển
│   ├── player/               # Player, PlayerState, LocalInput, camera
│   ├── combat/ creatures/ magic/ survival/ camp/ harvest/ building/ boss/
│   ├── nature/               # Digger, DugSoil, GroundMarks, ScorchMap, GpuField
│   ├── crafting/             # Crafting, RecipeCatalog, đồ nghề, đồ mặc
│   ├── wildlife/             # Animal, AnimalPack, WildlifePlanner, ambient
│   ├── saga/ audio/ data/ dev/ ui/
├── data/
│   ├── biomes/ items/ foods/ weapons/ gear/ recipes/ pieces/
│   ├── animals/              # 18 loài + 15 pack
│   ├── creatures/ effects/ saga/ weather/ characters/ music/
├── docs/
│   ├── CUU_GIOI.md           # thiết kế Cửu Giới + tiến độ
│   ├── CONTRACTS.md          # hợp đồng mô-đun và ngân sách hiệu năng
│   └── screenshots/          # ảnh dùng trong README
├── shaders/                  # terrain, foliage, ocean, sky, nature, VFX...
├── assets/                   # model/texture/âm thanh đã dựng
├── tools/blender/            # script dựng model và import
├── tools/dev/                # play, test, gd, gd_gpu, env
└── tests/                    # 13 bộ kiểm thử headless
```

## Tiến độ

| Mốc | Trạng thái |
|---|---|
| Giai đoạn 1–3: thế giới, chiến đấu, sinh tồn, saga, boss Hrímnir | **Xong** |
| Giai đoạn 4: CRAFT — chế tạo, đồ nghề, đồ mặc | **Xong** |
| Đợt 1 LIVING WORLD: LAND, PHYSICS, LIFE, UI | **Xong** — 24/12/2026 |
| Cửu Giới: Bifröst, lưu riêng từng cõi, Muspelheim/Niflheim và 6 cõi còn lại | **Bước tiếp theo** |

Chi tiết từng hạng mục, bằng chứng kiểm thử và thứ tự việc tiếp theo nằm trong [`docs/CUU_GIOI.md`](docs/CUU_GIOI.md); giao diện giữa các mô-đun nằm trong [`docs/CONTRACTS.md`](docs/CONTRACTS.md).

**Việc gần nhất:** sửa bố cục túi đồ cho đủ vật liệu mới, sửa nhãn vòng đồ nghề bị đè và thêm biểu tượng riêng cho toàn bộ món — commit `27f2b68`.

## Tài liệu và ghi công

- Thiết kế Cửu Giới và tiến độ: [`docs/CUU_GIOI.md`](docs/CUU_GIOI.md)
- Hợp đồng mô-đun, ngân sách hiệu năng: [`docs/CONTRACTS.md`](docs/CONTRACTS.md)
- Nguồn tài nguyên bên ngoài và điều kiện sử dụng: [`CREDITS.md`](CREDITS.md)

Template gốc bắt đầu từ Kenney 3D Platformer Starter Kit (mã MIT, asset CC0). Nhân vật, animation và nhiều model thú dùng gói Quaternius (CC0); nhạc dùng pack **10 Ambient Tracks Music Pack** của AlkaKrab; hiệu ứng hạt lấy ý tưởng một phần từ Vefects. Một số pack có điều kiện phát hành lại riêng — đọc [`CREDITS.md`](CREDITS.md) trước khi phát hành lại âm thanh hoặc hiệu ứng.
