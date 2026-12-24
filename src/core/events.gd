extends Node
## Bus tín hiệu toàn cục: UI và âm thanh nghe ở đây, không tham chiếu trực tiếp gameplay.
@warning_ignore_start("unused_signal")

signal player_spawned(player: Node3D)
signal weather_changed(weather_id: StringName)
signal day_started(day: int)
signal interact_focus_changed(prompt: String) ## "" khi không còn mục tiêu
signal notice(text: String)
signal player_died(player: Node3D)
signal combat_hit(at: Vector3, outcome: int, amount: float, target: Node3D) ## outcome: HitInfo.Outcome; HUD và VFX nghe
signal spell_cast(caster: Node3D, spell: SpellDef)
signal item_gained(id: StringName, count: int) ## người chơi của máy này vừa có thêm vật liệu, vật sử thi hoặc món ăn
signal structure_placed(id: StringName, at: Vector3)
signal structure_removed(id: StringName, at: Vector3)
signal boss_started(boss: Node3D) ## boss có display_title() -> String, health_ratio() -> float, phase: int
signal boss_ended(boss: Node3D, won: bool)
signal spell_learned(spell: SpellDef)
signal saga_changed ## bước nhiệm vụ hoặc tiến độ của nó vừa đổi
signal station_opened(kind: StringName) ## người chơi mở bảng chế tạo ở trạm này
signal ground_scorched(at: Vector3, radius: float) ## lửa chạm đất: Nature ghi đất cháy, cỏ héo
