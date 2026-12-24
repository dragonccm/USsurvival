class_name MusicSenses
extends RefCounted
## Nhìn Main thật và ghi ra MusicFacts. Chỉ đọc, không đổi gì trong game.

const NEAR := 30.0
const FAR := 48.0


## null khi thế giới chưa sẵn sàng.
static func look(main: Node) -> MusicFacts:
	var player: Player = main.player
	if player == null or not player.is_inside_tree() or player.process_mode == Node.PROCESS_MODE_DISABLED:
		return null
	var here := player.global_position
	var facts := MusicFacts.new()
	facts.alive = player.is_alive()
	facts.hour = main.state.time_of_day
	facts.night = main.state.night_amount()
	facts.weather = main.state.weather_id
	facts.step = main.saga.step()
	facts.boss = main.arena.stage in [BossArena.Stage.RISING, BossArena.Stage.FIGHT]
	facts.boss_falling = main.arena.stage == BossArena.Stage.FALLEN
	for foe: Creature in main.creatures.active():
		if foe.is_alive() and not foe.is_ally() and foe.senses.has_target() and _is_ours(foe.senses.target, player):
			_count(facts, foe.global_position.distance_to(here))
	for beast: Animal in main.wildlife.active():
		if beast.is_alive() and beast.quarry() == player:
			_count(facts, beast.global_position.distance_to(here))
	for hearth: Node3D in main.get_tree().get_nodes_in_group(&"hearth"):
		facts.hearth_gap = minf(facts.hearth_gap, hearth.global_position.distance_to(here))
	for shrine: RuneShrine in main.saga.shrines:
		if shrine.mode != RuneShrine.Mode.EMPTY:
			facts.shrine_gap = minf(facts.shrine_gap, shrine.global_position.distance_to(here))
	return facts


## Người chơi, hoặc linh hồn người chơi gọi ra.
static func _is_ours(target: Node3D, player: Player) -> bool:
	return target == player or (target is Creature and (target as Creature).summoner == player)


static func _count(facts: MusicFacts, gap: float) -> void:
	facts.hunters_near += int(gap < NEAR)
	facts.hunters_far += int(gap < FAR)
