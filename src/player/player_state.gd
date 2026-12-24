class_name PlayerState
extends RefCounted
## Chỉ số sống của một người chơi, thuần dữ liệu để test và đồng bộ mạng không cần scene.

signal refused(stat: StringName) ## đòi &"stamina" hoặc &"aether" mà không đủ; HUD nháy thanh đó

signal satchel_changed
signal gear_changed ## đổi đồ cầm tay hoặc đồ mặc

const EXHAUST_RECOVER := 0.25 ## phần thể lực phải hồi lại mới được chạy nước rút tiếp
const FOOD_SLOTS := 3
const BELT := 5 ## số ô ăn uống nhanh, phím 5–9
const POTION_GAP := 20.0 ## giây giữa hai lọ thuốc
const REFRESH_BELOW := 0.5 ## món đang có chỉ được ăn lại khi còn dưới phần này

var def: CharacterDef
var health: float
var stamina: float
var aether: float
var exhausted := false
var regen_wait := 0.0 ## giây còn lại trước khi thể lực bắt đầu hồi
var foods: Array[ActiveFood] = []
var satchel: Dictionary[StringName, int] = {}
var learned: Array[StringName] = [] ## phép học thêm, theo thứ tự ô 5, 6
var tool: StringName = WeaponCatalog.BASE ## đồ đang cầm
var last_tool: StringName = WeaponCatalog.BASE ## đồ cầm trước đó, để đổi qua lại
var worn: Dictionary[StringName, StringName] = {} ## chỗ mặc -> món đồ
var belt: Array[StringName] = [] ## món ở phím 5–9
var potion_wait := 0.0
var status := StatusEffects.new()
var ward := 0.0 ## lượng Khiên Cổ Ngữ còn hấp thụ được
var ward_time := 0.0


func _init(character: CharacterDef) -> void:
	def = character
	health = def.max_health
	stamina = def.max_stamina
	aether = def.max_aether
	satchel.assign(FoodCatalog.STARTING)
	belt.assign(FoodCatalog.ORDER.slice(0, BELT))


func max_health() -> float:
	return def.max_health + _from_food(&"max_health") + _from_gear(&"max_health")


func max_stamina() -> float:
	return def.max_stamina + _from_food(&"max_stamina") + _from_gear(&"max_stamina")


func max_aether() -> float:
	return def.max_aether + _from_food(&"max_aether")


## Trả giá một lần (nhảy, né, vung rìu). Không đủ thì từ chối và không trừ gì.
func try_spend_stamina(cost: float) -> bool:
	if stamina < cost:
		refused.emit(&"stamina")
		return false
	_spend(cost)
	return true


## Tiêu hao liên tục (chạy nước rút, bơi, khiên chịu đòn). Trả về false khi đã cạn.
func drain_stamina(amount: float) -> bool:
	_spend(amount)
	return stamina > 0.0


func try_spend_aether(cost: float) -> bool:
	if aether < cost:
		refused.emit(&"aether")
		return false
	aether -= cost
	return true


## Trừ khiên rune trước rồi mới tới máu. Trả về lượng máu thật sự mất.
func absorb(damage: float) -> float:
	var soaked := minf(ward, damage)
	ward -= soaked
	if ward <= 0.0:
		ward_time = 0.0
	var lost := minf(damage - soaked, health)
	health -= lost
	return lost


func tick(delta: float) -> void:
	potion_wait = maxf(potion_wait - delta, 0.0)
	if not foods.is_empty():
		_scale_to_maximums(_age_foods.bind(delta))
	if ward_time > 0.0:
		ward_time = maxf(ward_time - delta, 0.0)
		if ward_time == 0.0:
			ward = 0.0
	if health <= 0.0:
		return
	var stamina_rate := (def.stamina_regen + _from_food(&"stamina_regen")) * modifier(&"stamina_regen")
	var health_rate := (def.health_regen + _from_food(&"health_regen")) * modifier(&"health_regen")
	var aether_rate := (def.aether_regen + _from_food(&"aether_regen")) * modifier(&"aether_regen")
	var resist := resistances()
	var harm := status.tick(delta)
	for type: StringName in harm:
		absorb(harm[type] * float(resist.get(type, 1.0)))
	if health <= 0.0:
		return
	health = minf(health + health_rate * delta, max_health())
	aether = minf(aether + aether_rate * delta, max_aether())
	if regen_wait > 0.0:
		regen_wait = maxf(regen_wait - delta, 0.0)
		return
	stamina = minf(stamina + stamina_rate * delta, max_stamina())
	if stamina >= max_stamina() * EXHAUST_RECOVER:
		exhausted = false


## "" nếu ăn được, còn không là lý do để báo cho người chơi.
func eat_refusal(id: StringName) -> String:
	var food := FoodCatalog.find(id)
	if food == null or satchel.get(id, 0) <= 0:
		return "Trong túi không còn món này"
	if food.potion:
		return "" if potion_wait <= 0.0 else "Lọ thuốc trước còn chưa tan, chờ %d giây" % ceili(potion_wait)
	var current := food_in_belly(id)
	if current:
		return "" if current.ratio() < REFRESH_BELOW else "Vẫn còn no món này"
	return "" if foods.size() < FOOD_SLOTS else "Bụng đã đầy ba món"


func eat(id: StringName) -> bool:
	if health <= 0.0 or eat_refusal(id) != "":
		return false
	satchel[id] -= 1
	satchel_changed.emit()
	if FoodCatalog.find(id).potion:
		_drink(FoodCatalog.find(id))
		return true
	_scale_to_maximums(func() -> void:
		var food := FoodCatalog.find(id)
		var current := food_in_belly(id)
		if current:
			current.left = food.duration
		else:
			foods.append(ActiveFood.new(food, food.duration)))
	return true


func food_in_belly(id: StringName) -> ActiveFood:
	for food in foods:
		if food.def.id == id:
			return food
	return null


func _drink(potion: FoodDef) -> void:
	potion_wait = POTION_GAP
	for id in potion.cures:
		status.remove(id)
	if potion.effect:
		status.apply(potion.effect)
	health = minf(health + potion.heal, max_health())


## Món mới chưa có chỗ trên thắt lưng thì thế vào ô đầu tiên đã hết đồ.
func _keep_at_hand(id: StringName) -> void:
	if belt.has(id) or not FoodCatalog.ORDER.has(id):
		return
	for i in belt.size():
		if count_of(belt[i]) <= 0:
			belt[i] = id
			return


## Đặt một món vào ô ăn nhanh; món đang ở ô khác thì hai ô đổi chỗ.
func put_on_belt(id: StringName, slot: int) -> void:
	if not FoodCatalog.ORDER.has(id) or slot < 0 or slot >= belt.size():
		return
	var from := belt.find(id)
	if from >= 0:
		belt[from] = belt[slot]
	belt[slot] = id
	satchel_changed.emit()


func add_to_satchel(id: StringName, count := 1) -> void:
	satchel[id] = satchel.get(id, 0) + count
	_keep_at_hand(id)
	satchel_changed.emit()


func count_of(id: StringName) -> int:
	return satchel.get(id, 0)


func can_afford(cost: Dictionary[StringName, int]) -> bool:
	return cost.keys().all(func(id: StringName) -> bool: return count_of(id) >= cost[id])


## Trừ cả bộ hoặc không trừ gì.
func try_pay(cost: Dictionary[StringName, int]) -> bool:
	if not can_afford(cost):
		return false
	for id in cost:
		satchel[id] -= cost[id]
	satchel_changed.emit()
	return true


# --- Đồ cầm và đồ mặc ---

func owns(id: StringName) -> bool:
	return id == WeaponCatalog.BASE or count_of(id) > 0


## Đồ cầm tay đang có, theo thứ tự trong ItemCatalog.
func tools() -> Array[StringName]:
	return ItemCatalog.TOOLS.filter(owns)


func hold(id: StringName) -> bool:
	if id == tool or not ItemCatalog.TOOLS.has(id) or not owns(id):
		return false
	last_tool = tool
	tool = id
	gear_changed.emit()
	return true


func wear(id: StringName) -> bool:
	var gear := GearCatalog.find(id)
	if gear == null or not owns(id):
		return false
	_scale_to_maximums(func() -> void: worn[gear.slot] = id)
	_refit()
	return true


func take_off(slot: StringName) -> void:
	if worn.has(slot):
		_scale_to_maximums(func() -> void: worn.erase(slot))
		_refit()


func is_worn(id: StringName) -> bool:
	return worn.values().has(id)


## Hệ số chung của trạng thái và đồ mặc; 1.0 khi không có gì.
func modifier(key: StringName) -> float:
	var product := status.multiplier(key)
	for id: StringName in worn.values():
		product *= GearCatalog.find(id).modifiers.get(key, 1.0)
	return product


## Loại sát thương -> phần phải nhận, tính cả trạng thái lẫn đồ mặc.
func resistances() -> Dictionary:
	var out := status.resist()
	for id: StringName in worn.values():
		var gear := GearCatalog.find(id)
		for key in gear.modifiers:
			if key.begins_with("resist_"):
				var type := StringName(key.trim_prefix("resist_"))
				out[type] = float(out.get(type, 1.0)) * gear.modifiers[key]
	return out


## 0..1: chống rét được bao nhiêu nhờ áo và thuốc.
func warmth() -> float:
	var sum := 1.0 if status.has(&"frostward") else 0.0
	for id: StringName in worn.values():
		sum += GearCatalog.find(id).warmth
	return minf(sum, 1.0)


func _refit() -> void:
	_teach_status()
	gear_changed.emit()


func _teach_status() -> void:
	status.shorten.clear()
	for id: StringName in worn.values():
		var gear := GearCatalog.find(id)
		for effect in gear.shorten:
			status.shorten[effect] = status.shorten.get(effect, 1.0) * gear.shorten[effect]


func _from_gear(stat: StringName) -> float:
	var sum := 0.0
	for id: StringName in worn.values():
		sum += float(GearCatalog.find(id).get(stat))
	return sum


## Sống lại: bụng rỗng, sạch trạng thái, chỉ số về mức gốc. Túi đồ giữ nguyên.
func revive() -> void:
	foods.clear()
	status = StatusEffects.new()
	_teach_status()
	potion_wait = 0.0
	ward = 0.0
	ward_time = 0.0
	health = max_health()
	stamina = max_stamina()
	aether = def.max_aether
	exhausted = false
	regen_wait = 0.0


func to_dict() -> Dictionary:
	var belly := {}
	for food in foods:
		belly[String(food.def.id)] = food.left
	var bag := {}
	for id in satchel:
		bag[String(id)] = satchel[id]
	return {
		"health": health, "stamina": stamina, "aether": aether,
		"exhausted": exhausted, "regen_wait": regen_wait,
		"foods": belly, "satchel": bag, "learned": learned.map(func(id: StringName) -> String: return String(id)), "status": status.to_dict(),
		"ward": ward, "ward_time": ward_time,
		"tool": String(tool), "last_tool": String(last_tool), "worn": worn.values().map(func(id: StringName) -> String: return String(id)),
		"belt": belt.map(func(id: StringName) -> String: return String(id)), "potion_wait": potion_wait,
	}


## Dữ liệu có thể tới từ file hỏng hoặc mạng: món lạ bị bỏ, mọi số bị kẹp lại.
static func from_dict(d: Dictionary, character: CharacterDef) -> PlayerState:
	var s := PlayerState.new(character)
	var belly: Dictionary = d.get("foods", {})
	for id: String in belly:
		var food := FoodCatalog.find(StringName(id))
		if food and float(belly[id]) > 0.0 and s.foods.size() < FOOD_SLOTS:
			s.foods.append(ActiveFood.new(food, minf(float(belly[id]), food.duration)))
	if d.has("satchel"):
		s.satchel.clear()
		for id: String in d.satchel:
			if ItemCatalog.knows(StringName(id)):
				s.satchel[StringName(id)] = maxi(int(d.satchel[id]), 0)
	for id: Variant in d.get("learned", []):
		s.learned.append(StringName(id))
	_load_kit(s, d)
	s.status.load_dict(d.get("status", {}))
	s._teach_status()
	s.health = clampf(float(d.get("health", s.health)), 0.0, s.max_health())
	s.stamina = clampf(float(d.get("stamina", s.stamina)), 0.0, s.max_stamina())
	s.aether = clampf(float(d.get("aether", s.aether)), 0.0, s.max_aether())
	s.exhausted = bool(d.get("exhausted", false))
	s.regen_wait = maxf(float(d.get("regen_wait", 0.0)), 0.0)
	s.ward = maxf(float(d.get("ward", 0.0)), 0.0)
	s.ward_time = maxf(float(d.get("ward_time", 0.0)), 0.0)
	return s


## Bản lưu cũ chưa có những khoá này: cầm rìu râu, chưa mặc gì.
static func _load_kit(s: PlayerState, d: Dictionary) -> void:
	for key: String in ["last_tool", "tool"]:
		var id := StringName(str(d.get(key, WeaponCatalog.BASE)))
		if ItemCatalog.TOOLS.has(id) and s.owns(id):
			s.set(key, id)
	for entry: Variant in d.get("worn", []):
		var gear := GearCatalog.find(StringName(str(entry)))
		if gear and s.owns(gear.id):
			s.worn[gear.slot] = gear.id
	var saved: Array = d.get("belt", [])
	for i in mini(saved.size(), BELT):
		var id := StringName(str(saved[i]))
		if FoodCatalog.ORDER.has(id) and not s.belt.slice(0, i).has(id):
			var twin := s.belt.find(id)
			if twin >= 0:
				s.belt[twin] = s.belt[i]
			s.belt[i] = id
	s.potion_wait = clampf(float(d.get("potion_wait", 0.0)), 0.0, POTION_GAP)


func _spend(amount: float) -> void:
	stamina = maxf(stamina - amount, 0.0)
	regen_wait = def.stamina_regen_delay
	if stamina <= 0.0:
		exhausted = true


func _from_food(stat: StringName) -> float:
	var sum := 0.0
	for food in foods:
		sum += float(food.def.get(stat)) * food.strength()
	return sum


func _age_foods(delta: float) -> void:
	for i in range(foods.size() - 1, -1, -1):
		foods[i].left -= delta
		if foods[i].left <= 0.0:
			foods.remove_at(i)


## Giới hạn đổi thì lượng hiện có đổi theo cùng tỉ lệ: ăn lúc nửa máu vẫn là nửa máu, hết no không chết oan.
func _scale_to_maximums(change: Callable) -> void:
	var before := [max_health(), max_stamina(), max_aether()]
	change.call()
	health *= max_health() / before[0]
	stamina *= max_stamina() / before[1]
	aether *= max_aether() / before[2]
