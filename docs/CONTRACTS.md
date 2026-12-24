# Hợp đồng giữa các mô-đun

Quy ước: 1 đơn vị = 1 m, Y lên, mặt biển y = 0, model quay mặt về **-Z** trong Godot, gốc toạ độ ở chân.
Code Godot 4.8 GDScript có kiểu tĩnh; chú thích ngắn bằng tiếng Việt. Dữ liệu cân bằng nằm trong `data/**/*.tres`.
Lớp vật lý: 1 world, 2 player, 3 creatures, 4 props, 5 projectiles.

## Trạng thái các giai đoạn (24/12/2026)
| Giai đoạn | Nội dung | Trạng thái |
|---|---|---|
| 1 | Thế giới, nhân vật, camera, HUD, asset nền | Xong |
| 2 | Sinh tồn, chiến đấu, phép thuật, quái, trại | Xong |
| 3 | Saga, chặt cây, dựng nhà, rune, boss Hrímnir | Xong |
| 4 | CRAFT: chế tạo, đồ nghề, đồ mặc, vật liệu mới | Xong |
| 5 | LIVING WORLD: LAND, PHYSICS, LIFE, UI | Xong |
| 6 | Cửu Giới: Bifröst, lưu riêng từng cõi, 8 cõi | Chưa bắt đầu |

## A. Asset — `tools/blender/`, `assets/`
`tools/blender/build_all.py` chạy headless, tái lập được, xuất `.glb` vào `assets/models/`:
| file | nội dung | ngân sách |
|---|---|---|
| viking.glb | nhân vật + Armature, xương `hand_r`, `hand_l`, `head`; action: `idle walk run sprint jump fall land dodge swim attack` (`idle walk run sprint fall swim` lặp) | ≤ 2500 tam giác |
| axe.glb, staff.glb | gốc toạ độ ở chỗ nắm tay, cán dọc trục +Y | ≤ 400 |
| pine_a/b.glb, birch_a.glb | 2 mesh con LOD: `lod0`, `lod1`; surface `bark` và `leaves` | 500 / 60 |
| grass_a.glb, fern_a.glb | 3–6 card, 1 surface `leaves` | ≤ 16 |
| rock_a/b.glb | smooth shading | ≤ 200 |
| runestone.glb | bia khắc, có texture emission; surface `stone` | ≤ 500 |
| ruin_pillar.glb, ruin_arch.glb, standing_stone.glb | tàn tích đền | ≤ 500 |

Texture 128 hoặc 256 px sinh bằng numpy, nhúng trong glb (albedo; normal+roughness/metallic cho đá, giáp, vũ khí; emission cho rune). Vertex color R của lá = độ đung đưa (0 gốc, 1 ngọn).

## B. Thế giới — `src/world/`, `shaders/`, `scenes/world.tscn`, `data/biomes`, `data/weather`
`World` (`class_name World extends Node3D`, gốc của `scenes/world.tscn`):
```
signal ready_to_play                         # chunk quanh focus đã có mesh + va chạm
func setup(state: WorldState) -> void
func set_focus(target: Node3D) -> void       # tâm streaming
func spawn_point() -> Vector3                # trên cạn, gần tàn tích
func height_at(x: float, z: float) -> float  # độ cao địa hình
func water_height_at(x: float, z: float) -> float  # mặt sóng, khớp với shader biển
func set_weather(id: StringName, instant := false) -> void
func stats() -> Dictionary                   # chunks, instances, pending
```
World không tự tăng thời gian: `Main` gọi `state.advance()`, World chỉ đọc state mỗi frame.
World tạo WorldEnvironment + mặt trời và gọi `Graphics.register_environment()`; tôn trọng `Graphics.value("view"/"grass")` và `preset_changed`.
World ghi các global shader: `wind_dir, wind_strength, wetness, night_amount` (đã khai báo ở project.godot).
`IslandGenerator` (RefCounted, thuần toán, an toàn trên luồng phụ, tất định theo seed) tách khỏi node.

## C. Người chơi — `src/player/`, `src/ui/`, `scenes/player.tscn`, `scenes/hud.tscn`, `data/characters`
`PlayerIntent` (RefCounted): `move: Vector2, look_yaw: float, sprint, walk: bool, jump, dodge, interact, attack: bool` — nguồn nhập (bàn phím hoặc mạng) chỉ tạo Intent.
`PlayerState` (RefCounted): HP/Stamina/Aether, `to_dict/from_dict`, `try_spend_stamina`, `tick(delta)`; test được không cần scene.
`Player` (`class_name Player extends CharacterBody3D`, gốc của `scenes/player.tscn`):
```
var state: PlayerState
var intent_source: Callable                  # () -> PlayerIntent; mặc định là LocalInput
func setup(world: World) -> void             # dùng water_height_at để bơi
func is_invulnerable() -> bool
```
Camera nằm riêng (`CameraRig`), không là con của thân nhân vật. `Hud.bind(player: Player, state: WorldState)`.

## Main — `scenes/main.tscn`, `src/core/main.gd` (orchestrator viết)

## Ngân sách hiệu năng
Máy đích: GTX 1650 4 GB, i3-10105, ít RAM trống. Mức `medium`, 1080p: ≥ 60 FPS (khung ≤ 14 ms GPU), ≤ 1500 draw call, ≤ 1 GB VRAM, không khựng > 8 ms khi nạp chunk.
Tránh: SDFGI, SSR, đọc depth/screen texture ngoài shader biển, đèn đổ bóng ngoài mặt trời.

## Chạy
- `tools/dev/gd.sh --import`, `tools/dev/gd.sh -s res://tests/x.gd` (không GPU, có khoá)
- `tools/dev/gd_gpu.sh <scene> -- <args>` (GPU thật, màn hình ảo, không hiện cửa sổ)
- `tools/dev/env.sh` có `$BLENDER`.

---
# Giai đoạn 2 — Sinh tồn, chiến đấu, phép thuật

Lõi chung đã viết (chỉ đọc): `src/combat/*` (HitInfo, Combat, StatusEffects), `src/data/{effect,food,weapon,spell,creature}_def.gd`, `Events.{player_died, combat_hit, spell_cast}`, `World.rain()`.
Người nhận đòn phát `Events.combat_hit` đúng một lần cho mỗi cú trúng. Không có sát thương đồng đội (`Combat.hostile`).
Va chạm: quái ở lớp 3, đạn ở lớp 5; đạn quét tia mỗi tick (không dùng Area3D cho vật bay nhanh).
Mọi thứ sinh ra nhiều lần (đạn, VFX, đèn) lấy từ pool. Tối đa 8 đèn động không đổ bóng cùng lúc.

## A2. Asset
Mọi model quay mặt -Z, gốc ở chân; clip khi trúng đích đúng `hit_time` trong .tres.
| file | nội dung |
|---|---|
| viking.glb | dáng mới; clip thêm: `attack_2 attack_3 block parry hurt stagger cast eat sit death` (`block sit` lặp); di chuyển: `idle_2 turn_l turn_r walk_back walk_fl walk_fr walk_bl walk_br strafe_l strafe_r swim_idle` |
| shield.glb | khiên tròn Viking, gốc ở tay nắm, mặt khiên hướng -Z của `hand_l` |
| draugr.glb | ≤ 2200 tam giác, clip `idle walk run attack attack_2 hurt stagger rise death`, vũ khí gắn liền ở `hand_r` |
| skeleton_archer.glb | ≤ 2200, clip `idle walk run draw aim shoot hurt stagger death`, cung ở `hand_l`, xương `arrow` ở `hand_r` |
| ice_wolf.glb | ≤ 1500, clip `idle walk run attack hurt howl death`; vật liệu `spirit` có emission |
| arrow.glb | mũi tên bay theo -Z, gốc ở mũi |
| hearth.glb, shelter.glb, furs.glb, table.glb, trophy.glb | bếp đá; lều gỗ Viking mái dốc hở khói, một phía mở, đứng thẳng đi vào được; đồ tiện nghi |
| food_meat.glb, food_honey.glb, food_soup.glb, food_mead.glb, food_mushroom.glb | vật nhặt ≤ 200 tam giác |

## B2. Người chơi, sinh tồn, HUD — `src/player`, `src/ui`, `src/survival`, `data/{foods,weapons,effects,characters}`, `scenes/{player,hud,dev_player}.tscn`
`PlayerIntent` thêm: `look_pitch: float, block: bool, cast_slot: int = -1, eat_slot: int = -1`.
Phím: chuột phải đỡ/parry, 1–4 phép, 5–9 ăn món thứ 1–5, E tương tác.
`PlayerState` thêm: `max_health()/max_stamina()/max_aether()` (gốc + thức ăn), `foods` (≤ 3 món khác nhau, có thời gian còn lại, giá trị giảm dần cuối hạn), `satchel: Dictionary[StringName,int]`, `status: StatusEffects`, `ward: float` + `ward_time: float` (lớp hấp thụ của Khiên Cổ Ngữ, trừ trước máu), `try_spend_aether(cost)`. Tất cả đi qua `to_dict/from_dict`.
`Player` thêm:
```
var faction := Combat.PLAYERS
var caster: SpellCaster                      # con của Player, do D2 viết
func take_hit(hit) / is_alive() / aim_point() / on_parried(by)
func aim() -> Dictionary                     # {origin: Vector3, direction: Vector3} suy từ intent, hội tụ vào tâm ngắm
func hand_point() -> Vector3                 # điểm phép bật ra (tay trái)
func respawn(at: Vector3) -> void
```
`Survival` (`src/survival/survival.gd`, Node con của Player): Ướt khi mưa không có mái hoặc bơi; Nghỉ Ngơi khi ở gần bếp đang cháy + dưới mái, thời gian = 240 s + 60 s × điểm tiện nghi (mỗi loại tính một lần).
`Pickup` (`src/survival/pickup.gd`): `static func drop(parent: Node, id: StringName, at: Vector3, how_many := 1) -> Pickup` (món ăn: bấm E; vật liệu và vật sử thi: lại gần 3,6 m là tự bay vào túi; tự phát `Events.item_gained`).
Nhóm `&"hearth"`: có `is_lit() -> bool`. Nhóm `&"comfort"`: có `comfort_kind: StringName`, `comfort_points: int`.

## C2. Sinh vật — `src/creatures`, `data/creatures`, `scenes/dev_creatures.tscn`
```
class_name Creatures extends Node3D
func setup(world: World, state: WorldState) -> void
func set_focus(target: Node3D) -> void
func spawn(id: StringName, at: Vector3, summoner: Node3D = null, lifetime := 0.0) -> Creature
class_name Creature extends CharacterBody3D   # theo quy ước Combat; signal died(creature)
```
Mặt đất chỉ có va chạm trong khoảng 20 m quanh người chơi: ngoài đó phải bám `World.height_at`.
Id: `draugr`, `skeleton_archer`, `ice_wolf`.

## D2. Phép và trại — `src/magic`, `src/camp`, `shaders/vfx*`, `data/spells`, `scenes/dev_magic.tscn`
```
class_name SpellCaster extends Node          # con của Player, tên node "SpellCaster"
var slots: Array[SpellDef]                   # chain_lightning, fireball, ward, summon_wolf
var creatures: Creatures                     # Main gán; null thì phép triệu hồi từ chối
func setup(player: Player) -> void
func try_cast(slot: int) -> bool             # trừ Aether, bắt đầu niệm
func tick(delta: float) -> void              # Player gọi mỗi tick vật lý
func is_casting() -> bool
func cooldown_left(slot: int) -> float
func interrupt() -> void                     # Player gọi khi bị choáng / né / chết; hoàn lại Aether nếu phép chưa bật ra
signal cast_started(spell: SpellDef)         # Player phát clip `cast`
class_name Camp extends Node3D               # bếp, lều, đồ tiện nghi, vài món ăn, gần điểm xuất phát
func setup(world: World) -> void
func respawn_point() -> Vector3              # cạnh bếp lửa
```
Bếp (`Hearth`) ở nhóm `hearth` và `interactable`; mưa không có mái thì tắt, bấm E để nhóm lại.

## Main (orchestrator): tạo Creatures, Camp, nối `caster.creatures`, xử lý chết → hồi sinh.

## Không khí và chuyển động
- `SkyController` ghi biến shader toàn cục `aurora_glow` (vec3); `MagicAir` (con của World) giữ hạt và sương, lượng theo khoá `motes` của `Graphics`.
- Cây cỏ thêm: `flowers_a heather_a moonbell_a` (≤ 16 tam giác), `glowcap_a` (≤ 220).
- Tầng giữa của rừng: `bush_a bush_b broom_a juniper_a pine_young pine_old pine_bent tallgrass_a bilberry_a log_a stump_a cliff_a rocks_a`; ngân sách tam giác ở `tools/blender/build_all.py`.
- `ScatterDef`: `min_slope_deg` (chỉ mọc trên sườn), `edge` (bìa rừng, quanh trảng), `collision_length` (thân cây đổ).
- `World.level_ground(at, radius)` san phẳng nền, `add_clearing(at, radius)` dọn cây; gọi sau `setup()` và trước khung hình đầu tiên.
- Biến shader toàn cục `hero_at`: lá chắn giữa camera và nhân vật tự rã. `Backdrop`: núi xa, một mesh ≤ 6000 tam giác.
- SSAO chỉ bật ở mức high (tốn 2,3–2,9 ms trên GTX 1650).
- Số liệu cảm giác di chuyển: `data/characters/*_motion.tres` (`MotionFeel`).

## Thú rừng — `src/wildlife`, `data/animals`
```
class_name Wildlife extends Node3D
func setup(world: Node, state: WorldState, keep_out: Array[Vector3] = []) -> void
func set_focus(target: Node3D) -> void
func spawn_pack(ids: Array[StringName], at: Vector3, night_hunter := false) -> AnimalPack
class_name Animal extends CharacterBody3D    # theo quy ước Combat; signal died(animal)
func quarry() -> Node3D                      # kẻ nó đang săn hoặc húc; null nếu hiền
```
Id: `deer stag wolf fox bull`. Quái và linh hồn đồng minh bỏ qua thú (`CreatureSenses.ignores`), trừ con đang nhắm vào chúng hoặc người triệu hồi; bị đánh thì đánh trả.

---
# Giai đoạn 3 — Saga: chặt cây, dựng nhà, rune, boss

Khung chung đã viết: `src/items/item_catalog.gd` + `data/items/*.tres` (wood stone resin bone; rune_fire rune_frost rune_storm giant_heart là vật sử thi), `PlayerState.{count_of, can_afford, try_pay, add_to_satchel, satchel_changed, learned}`, `WorldState.{felled, structures, saga}` + `spot_key()`, `SaveGame` (`user://saga.json`; Main lưu mỗi 60 s, khi tạm dừng và khi đóng cửa sổ; chạy có tham số thì KHÔNG lưu, trừ `--save=đường_dẫn`), tín hiệu mới trong `Events`, phím B xây, Tab túi, R và F ô phép 5, 6.
Mọi thứ lưu trong WorldState phải là kiểu JSON (số có thể đọc lại thành float: ép kiểu khi nạp). Nhặt được gì thì người cho gọi `state.add_to_satchel` rồi phát `Events.item_gained`.
Khi `LocalInput.building = true`, chuột, E, lăn chuột và phím số đi ra tín hiệu `build_pressed(action)`, không tới Intent.
Vị trí cây cỏ và đất phải tất định theo seed: khoá `felled` dựa vào đó.
```
World.clear_plants(at: Vector3, radius: float)      # A: cỏ, bụi biến mất ngay; tự nhớ cho chunk nạp lại sau
                                                     # không ghi vào file lưu: nạp game xong thì nhà phải gọi lại cho từng mảnh
World.plants_near(at, reach) -> Array[PlantSpot]     # A: cây, đá, gỗ còn đứng; World.fell_plant(spot) cho nó biến mất hẳn (hết va chạm, ghi felled)
Harvest.strike(player) -> bool                      # A
Building.{setup, set_player, respawn_point, is_home, is_roofed, active, mode_changed, set_active, try_build(id, at, yaw, payer) -> lý do hoặc "", dismantle(piece, payer), rules.forbid(at, bán_kính, lý_do), stability.pieces}   # B; mảnh ở data/pieces, model tools/blender/homestead.py, thử bằng --house (src/dev/pilot_build.gd)
BossArena.{setup, set_player, gate, defeated, RADIUS}                        # C
SpellCaster.learn(id: StringName) -> void           # C: thêm vào ô 5/6, ghi state.learned, phát Events.spell_learned
Saga.{setup(main), step(), current(), targets(), is_after(id), shrines, volva, chapter_opened, voiced}   # D, xem dưới
```

### Boss và phép học sau (đã xong)
- Nhóm `giant`: thân quá to để coi là một điểm. Phép và đạn đọc `body_axis()` (hai đầu trục) và `body_radius()`; xem `GiantBody`.
- `World.set_weather(id, instant, seconds)`: `seconds` là thời gian chuyển. `WeatherDef.dusk`: tối sầm giữa ban ngày. `NightWatch.paused`: ngừng gọi quái đêm.
- `BossArena.is_active()` là đang gọi hoặc đang đánh; thời tiết khác chen vào lúc đó được nhớ lại và trả sau trận.
- Hạt môi trường (`Precipitation`, `MagicAir`) chỉ ẩn hiện, đừng tắt bật `emitting`: `preprocess` chạy bù cả vòng đời hạt trong một khung.
- Chụp và đo: đầu file `src/dev/boss_pilot.gd`.

### Saga (đã xong) — `src/saga`, `data/saga/*.tres`
- `Saga.ORDER`: volva, gather, house, rest, runes, altar, crown, free. Lời và số cần ở `data/saga` (`SagaStep`); điều kiện xong ở `Saga._tally()`.
- `current()` -> `{title, text, progress: [có, cần], target: Vector3|null, parts: [{label, have, need}], targets: [{at, color, label}]}`, `{}` khi đã khép. Đổi thì phát `Events.saga_changed`.
- `state.saga` = `{step, seen, wood, stone, slain: {rune: [chỉ số]}, taken: [rune], won}`. `_repair()` nhận mọi file cũ hay hỏng; `_settle_rewards()` trả lại phép, rune, trái tim còn thiếu nên gọi lại bao nhiêu lần cũng được.
- `Saga.setup` gọi cuối trong `Main._ready()`, trước khung hình đầu (còn dọn cây được). `RuneSites.pick` chọn ba trại theo seed; lính gác thay quân của trại đó.
- `CampKeeper.{member_died(camp_id, index), muster, bury, rouse, present}`; `Survival.is_resting()`; `Building.hearth_point()`; `World.{blessing, runestones()}`; `Runestone.{speaker, prompt}`; `BossBar.is_showing()`.
- `Main.begin_anew()`: `SaveGame.retire()` chỉ khi đang lưu thật, `Vfx.renew()`, nạp lại cảnh.
- Test dựng `Main` thật PHẢI đặt `DevArgs.forced = {"save": chỗ_tạm}` trước, nếu không Main tưởng là người chơi và ghi đè file lưu của họ.
- Shader: `pow(1.0 - h, n)` với `h` nội suy có thể âm một chút, ra NaN và loé trắng cả vùng: bọc `max(..., 0.0)`. Cột sáng nhìn ban ngày phải trộn màu (`rune_beam`), cộng sáng thì mất hút vào trời.
- Chụp và chơi tự động: đầu file `src/dev/saga_pilot.gd`. `--shot=none` để chạy bot không cần ảnh.

---
# Giai đoạn 4 — CRAFT: chế tạo, đồ nghề, đồ mặc — `src/crafting`, `src/items`, `data/{items,weapons,gear,recipes,foods}`

- Vật liệu có sẵn để rơi ra (`Pickup.drop`): `wood stone fiber resin bone hide feather clay dirt charcoal rope leather iron_ore iron_ingot ember_shard fish_raw venom_gland troll_blood spirit_dust arrow`; món ăn: `berries` và các món cũ.
- `Player.tool_id() -> StringName`: đồ đang cầm (`axe shovel pickaxe spear bow hand_torch iron_axe iron_sword`). `Player.weapon: WeaponDef` có `job`: `&"dig"` (xẻng), `&"mine"` (cuốc), `&"fell"` (rìu), `&"light"` (đuốc), `&""`.
- `Player.tool_worker: Callable` — `(player: Player, weapon: WeaponDef) -> bool`: ai làm việc với đất (PHYSICS) gán vào đây. Được gọi đúng lúc lưỡi chạm đích, khi nhát vung không trúng kẻ địch và không trúng cây đá; trả về true nếu có tác dụng (khựng đòn, rung camera).
- `HarvestRules.RULES[...]` nhận thêm khoá `"needs": &"mine"` (chỉ cuốc chim đập được) và `"extra": {id: xác_suất}`; `WeaponDef.fell_power/mine_power` nhân số nhát.
- `PlayerState.{tool, worn, belt, tools(), hold(id), wear(id), take_off(slot), modifier(key), resistances(), warmth(), gear_changed}`. Hiệu ứng lên người chơi hãy hỏi `state.modifier(&"move_speed")` thay cho `state.status.multiplier`.

---
# Giai đoạn 5 — LIVING WORLD: LAND, PHYSICS, LIFE, UI (đã xong)

## LAND — `src/world`, `data/biomes`, `data/animals`
- `IslandGenerator.land_at(x, z) -> StringName`: `&"island"`, `&"swamp"` (Myrkmýrr) hoặc `&"desert"` (rìa Múspell, gồm cả thảo nguyên khô).
- 8 biome trong `data/biomes`: `forest`, `meadow`, `highland`, `steppe`, `swamp`, `sand`, `oasis`, `ember`; scatter và âm thanh/màu đất chọn theo biome và lớp `land_weights()`.
- Thú rừng dùng 15 kiểu bầy trong `Wildlife.PACKS` và 18 định nghĩa trong `data/animals`; `WildlifePlanner.plan()` tất định theo seed và tránh trại, tàn tích, chốn linh thiêng.
- Mọi thay đổi địa hình do người chơi ghi vào `WorldState.dug` và `WorldState.scorched`; `WorldState` là dữ liệu thuần JSON để lưu.

## PHYSICS — `src/nature`, `shaders/nature_*`
- `World.dig(at, radius, depth) -> {refusal: String, moved: float}`: đào khi `depth > 0`, đắp khi `depth < 0`; chỉ gọi được qua `Nature.digger` đã setup.
- `Digger.refusal(at, radius, depth)`, `Digger.strike(player, fill)`, `Digger.lock(at, radius)`; khoá đất quanh rễ cây, chân mảnh nhà và chốn linh thiêng.
- `DugSoil.stroke()` là phần dữ liệu: lưới 1 m, độ lệch tối đa `DEEPEST`/`HIGHEST`, tự lở theo `SLUMP`. Mỗi chunk nhận bản chụp qua `ChunkJob.dug`.
- `Nature.setup(world, state, building)`, `Nature.set_player(player)` nối `player.tool_worker` cho đồ nghề có `job == &"dig"`.
- `Nature.burn(at, radius)` và `Events.ground_scorched` ghi `state.scorched`; `ScorchMap.amount()` quyết định vết cháy phai dần theo ngày.
- `GroundMarks.{set_dug, set_scorch, set_heat, value}` giữ `nature_map`; `GpuField.step()` cập nhật `trample_map` (cỏ bị đè) và `ripple_map` (gợn nước). Hai map này là shader global khai báo ở `project.godot`.
- `Events.ground_scorched` và `Events.day_started` là tín hiệu nối giữa lửa/ngày và `Nature`; không node nào tự ý sửa shader global ngoài `Nature`/`GroundMarks`.

## LIFE — `src/wildlife`, `src/harvest`
- Thú có `Animal`/`AnimalPack`/`PackDef`; mỗi loài khai báo `drops` và hành vi trong `data/animals/<id>.tres`.
- Quy tắc chặt/đập nằm trong `HarvestRules.RULES`: `extra` là xác suất vật liệu phụ (sợi, quả, lông, đất sét, than hồng…); `resin` là xác suất nhựa thông. Nhặt đồ vẫn đi qua `Pickup.drop()`.
- Vật liệu thô mới: `fiber`, `hide`, `feather`, `clay`, `dirt`, `charcoal`, `rope`, `leather`, `iron_ore`, `iron_ingot`, `ember_shard`, `fish_raw`, `venom_gland`, `troll_blood`, `spirit_dust`; đều phải có trong `ItemCatalog.ORDER` trước khi rơi vào thế giới.

## CRAFT/UI — `src/crafting`, `src/ui`, `data/recipes`, `data/pieces`
- `RecipeCatalog.find(id)`, `RecipeCatalog.all()`, `RecipeCatalog.is_slow(recipe)`; 29 công thức, 6 nhóm, trạm: tay không, `workbench`, `forge`, `tannery`, `hearth`, `cauldron`.
- `Crafting.{setup, station_near, stations_near, refusal, start, stop_hand, queue_of, done_at, collect}`; món nhanh nằm ở `hand`, món trạm xếp hàng trong `station`.
- `SatchelPanel` chỉ đọc `PlayerState`; nhận `toggled(on)` để `Hud` ẩn/hiện bảng phím và thanh hành động. `ToolWheel` phát `local_input.ask_tool()` qua `Player`; `CraftPanel` tạm dừng cây khi mở.
- `NorseIcons.draw(item, id, center, radius, tint)` phải có nhánh cho mọi `icon` của `data/items` và `data/foods`; icon mới không được rơi vào hình rune mặc định.
- Mọi UI đọc số liệu qua `PlayerState.count_of()`/`can_afford()`; riêng `WeaponCatalog.BASE` (`axe`) luôn hiển thị như đang có 1 dù không nằm trong túi.
