class_name BossHazards
extends Node3D
## Những thứ còn gây hại sau khi tay chuỳ đã dừng: sóng chạy, gai mọc, băng rơi, tảng băng bay.
## Mọi sát thương của boss lên người chơi đi qua strike().

const BODY := 0.34 ## bán kính thân người chơi
const WAVE_SPEED := 9.5
const WAVE_HALF := 0.55
const WAVE_ARMED := 4.0 ## trong vòng này sóng chưa gây hại: người áp sát chỉ phải né dấu tròn, không phải né hai lần liền
const WAVE_CLEAR := 0.5 ## chân cao hơn mức này là đã nhảy qua
const TALL := 2.6
const STAR_FALL := 0.42 ## giây rơi, sau khi dấu báo đã gần đầy
const STAR_HEIGHT := 17.0
const STARS := 12

var fx: BossFx
var source: Jotunn

var _pending: Array[Dictionary] = [] ## {left, at, radius, move, kind}
var _waves: Array[Dictionary] = []
var _stars: Array[IceStar] = []
var _boulder: IceBoulder


func _init(p_fx: BossFx) -> void:
	fx = p_fx
	name = "BossHazards"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_boulder = IceBoulder.new(self)
	add_child(_boulder)
	for i in STARS:
		var star := IceStar.new(fx)
		add_child(star)
		_stars.append(star)


func boulder() -> IceBoulder:
	return _boulder


func warm() -> void:
	fx.vfx.warm(_boulder)
	fx.vfx.warm(_stars[0])


## Mọi kẻ địch của boss trong vòng tròn nằm ngang. Trả về số người trúng (đỡ được cũng tính).
func strike(at: Vector3, radius: float, move: JotunnMove, origin: Vector3, share := 1.0, projectile := false) -> int:
	return strike_if(at, radius + BODY, move, origin, share, projectile, func(_who: Node3D, _flat: Vector2) -> bool: return true)


func strike_if(at: Vector3, radius: float, move: JotunnMove, origin: Vector3, share: float, projectile: bool, test: Callable) -> int:
	var hits := 0
	for who: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if not Combat.hostile(who.faction, source.faction) or not who.is_alive() or Wild.is_animal(who):
			continue
		var gap := who.global_position - at
		if absf(gap.y) > TALL or Vector2(gap.x, gap.z).length() > radius or not test.call(who, Vector2(gap.x, gap.z)):
			continue
		if hurt(who, move, origin, share, projectile) != HitInfo.Outcome.IGNORED:
			hits += 1
	return hits


func hurt(who: Node3D, move: JotunnMove, origin: Vector3, share := 1.0, projectile := false) -> HitInfo.Outcome:
	var hit := HitInfo.create(source, source.faction, move.damage.duplicate(), move.stagger * share)
	hit.origin = origin
	hit.knockback = move.knockback * share
	hit.can_parry = move.can_parry
	hit.is_projectile = projectile
	hit.status = move.status
	return who.take_hit(hit.scaled(share))


func wave(at: Vector3, reach: float, move: JotunnMove) -> void:
	_waves.append({"at": at, "radius": 1.0, "reach": reach, "move": move, "hit": [], "view": fx.wave()})


## Hàng gai chạy từ from theo hướng direction, mỗi gai mọc trễ hơn gai trước.
func spike_line(from: Vector3, direction: Vector3, length: float, delay: float, move: JotunnMove) -> void:
	var count := int(length / 1.35)
	for i in count:
		var at := from + direction * (1.2 + i * 1.35)
		_pending.append({"left": delay + i * 0.045, "at": at, "radius": move.radius, "move": move, "kind": &"spike", "tall": lerpf(1.5, 2.7, float(i) / count)})


func star(at: Vector3, delay: float, move: JotunnMove) -> void:
	fx.mark().circle(at, move.radius, delay)
	_pending.append({"left": delay - STAR_FALL, "at": at, "radius": move.radius, "move": move, "kind": &"star_fall"})


func is_busy() -> bool:
	return not (_pending.is_empty() and _waves.is_empty() and not _boulder.is_flying())


func clear() -> void:
	_pending.clear()
	for w in _waves:
		w.view.visible = false
	_waves.clear()
	_boulder.vanish()
	for s in _stars:
		s.visible = false
	fx.clear()


func _physics_process(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var item := _pending[i]
		item.left -= delta
		if item.left <= 0.0:
			_pending.remove_at(i)
			_go_off(item)
	for i in range(_waves.size() - 1, -1, -1):
		if not _advance_wave(_waves[i], delta):
			_waves.remove_at(i)


func _go_off(item: Dictionary) -> void:
	match item.kind:
		&"spike":
			fx.spike(item.at, item.tall)
			_shake(item.at, 0.10, 9.0)
			strike(item.at, item.radius, item.move, item.at)
		&"star_fall":
			for s in _stars:
				if not s.visible:
					s.fall(item.at, STAR_HEIGHT, STAR_FALL)
					break
			item.kind = &"star_land"
			item.left = STAR_FALL
			_pending.append(item)
		&"star_land":
			fx.impact(item.at, 0.55)
			fx.spike(item.at, 1.5, 1.1)
			_shake(item.at, 0.30, 12.0)
			strike(item.at, item.radius, item.move, item.at, 1.0, true)


func _advance_wave(w: Dictionary, delta: float) -> bool:
	w.radius += WAVE_SPEED * delta
	var share: float = w.radius / w.reach
	(w.view as BossWave).show_at(w.at, w.radius, share)
	if share >= 1.0:
		return false
	if w.radius < WAVE_ARMED:
		return true
	var hit: Array = w.hit
	strike_if(w.at, w.radius + WAVE_HALF, w.move, w.at, 1.0, false, func(who: Node3D, flat: Vector2) -> bool:
		if who in hit or flat.length() < w.radius - WAVE_HALF or who.global_position.y - w.at.y > WAVE_CLEAR:
			return false
		if who.has_method(&"is_invulnerable") and who.is_invulnerable():
			return false
		hit.append(who)
		return true)
	return true


func _shake(at: Vector3, strength: float, reach: float) -> void:
	if is_instance_valid(source.target):
		var near := 1.0 - source.target.global_position.distance_to(at) / reach
		if near > 0.0:
			source.target.shake(strength * near)
