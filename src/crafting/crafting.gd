class_name Crafting
extends Node
## Chế tạo: trạm nào đang ở gần, đủ đồ không, việc làm tay đang dở, và các mẻ nung nấu ở từng trạm.
## Mẻ ở trạm nằm trong WorldState.workshops nên lưu lại được: {at, station, queue: [[công thức, số, tiến độ 0..1]], done: {id: số}}.

signal changed ## mẻ ở trạm hoặc việc tay đổi số lượng
signal made(output: StringName, count: int, recipe: RecipeDef)

const GROUP := &"crafting"
const REACH := 4.5 ## m quanh trạm vẫn làm được
const HEAT_REACH := 4.0 ## m từ vạc tới bếp đang cháy
const SAME_SPOT := 0.6 ## m
const QUEUE_MAX := 4 ## số mẻ khác nhau xếp hàng ở một trạm
const AMOUNT_MAX := 20
const HINTS: Dictionary[StringName, String] = {
	&"shovel": "Đủ đồ làm xẻng đá rồi! Bấm C để chế tạo",
	&"bow": "Đủ đồ làm cung săn rồi! Tới bàn thợ và bấm C",
}

var hand: RecipeDef ## việc đang làm bằng tay; null là rảnh
var hand_left := 0
var hand_progress := 0.0 ## 0..1 của món đang làm

var _state: WorldState
var _player: Player
var _hinted: Array[StringName] = []
var _hint_wait := 4.0


func setup(state: WorldState, player: Player) -> void:
	_state = state
	_player = player
	add_to_group(GROUP)
	Events.structure_removed.connect(_on_structure_removed)


# --- Trạm quanh người ---

## Trạm loại này gần nhất trong tầm tay, null nếu không có.
func station_near(kind: StringName) -> Node3D:
	var best: Node3D
	var nearest := REACH
	for node: Node3D in get_tree().get_nodes_in_group(&"hearth" if kind == &"hearth" else CraftStation.GROUP):
		if node is CraftStation and node.kind != kind:
			continue
		var distance := node.global_position.distance_to(_player.global_position)
		if distance < nearest:
			nearest = distance
			best = node
	return best


## Các trạm đang với tới, luôn có "" (tay không) ở đầu.
func stations_near() -> Array[StringName]:
	return RecipeCatalog.STATIONS.filter(func(kind: StringName) -> bool: return kind == &"" or station_near(kind) != null)


## Trạm có đủ lửa để chạy không: bếp phải cháy, vạc phải ở cạnh bếp cháy.
func is_hot(kind: StringName, at: Vector3) -> bool:
	if kind != &"hearth" and kind != &"cauldron":
		return true
	var reach := SAME_SPOT if kind == &"hearth" else HEAT_REACH
	return get_tree().get_nodes_in_group(&"hearth").any(func(node: Node) -> bool:
		return node is Hearth and node.is_lit() and node.global_position.distance_to(at) <= reach)


# --- Làm đồ ---

func max_amount(recipe: RecipeDef) -> int:
	var most := AMOUNT_MAX
	for id in recipe.cost:
		most = mini(most, _player.state.count_of(id) / recipe.cost[id])
	return most


## "" nếu làm được ngay, còn không là lý do.
func refusal(recipe: RecipeDef, amount := 1) -> String:
	if not _player.is_alive():
		return "Đã ngã xuống"
	if recipe.station != &"":
		var station := station_near(recipe.station)
		if station == null:
			return "Cần đứng cạnh %s" % RecipeCatalog.STATION_NAMES[recipe.station].to_lower()
		if not is_hot(recipe.station, station.global_position):
			return "Bếp đã tắt, hãy nhóm lửa" if recipe.station == &"hearth" else "Vạc cần bếp lửa đang cháy ở ngay cạnh"
		if RecipeCatalog.is_slow(recipe):
			var shop := _shop_at(station.global_position)
			if not shop.is_empty() and shop.queue.size() >= QUEUE_MAX and shop.queue[-1][0] != String(recipe.id):
				return "Trạm đang bận bốn mẻ, chờ xong đã"
	if max_amount(recipe) < amount:
		return "Chưa đủ vật liệu"
	return ""


## Bắt đầu làm. Việc tay chạy ngay, mẻ nung nấu xếp hàng ở trạm. Trả về "" hoặc lý do từ chối.
func start(recipe: RecipeDef, amount := 1) -> String:
	var no := refusal(recipe, amount)
	if no != "":
		return no
	if RecipeCatalog.is_slow(recipe):
		var cost: Dictionary[StringName, int] = {}
		for id in recipe.cost:
			cost[id] = recipe.cost[id] * amount
		_player.state.try_pay(cost)
		var shop := _open_shop(recipe.station, station_near(recipe.station).global_position)
		if not shop.queue.is_empty() and shop.queue[-1][0] == String(recipe.id):
			shop.queue[-1][1] += amount
		else:
			shop.queue.append([String(recipe.id), amount, 0.0])
	else:
		hand = recipe
		hand_left = amount
		hand_progress = 0.0
	changed.emit()
	return ""


func stop_hand() -> void:
	if hand:
		hand = null
		hand_left = 0
		hand_progress = 0.0
		changed.emit()


# --- Mẻ ở trạm ---

func queue_of(station: Node3D) -> Array:
	var shop := _shop_at(station.global_position)
	return shop.get("queue", [])


func done_at(station: Node3D) -> Dictionary:
	var shop := _shop_at(station.global_position)
	return shop.get("done", {})


func is_working(station: Node3D) -> bool:
	var shop := _shop_at(station.global_position)
	return not shop.is_empty() and not shop.queue.is_empty() and is_hot(StringName(shop.station), station.global_position)


## Lấy hết đồ đã xong vào túi. Trả về có lấy được gì không.
func collect(station: Node3D) -> bool:
	var shop := _shop_at(station.global_position)
	if shop.is_empty() or shop.done.is_empty():
		return false
	_hand_over(shop.done)
	shop.done = {}
	_tidy(shop)
	changed.emit()
	return true


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_work_hand(delta)
	for shop: Dictionary in _state.workshops:
		_work_shop(shop, delta)
	_hint_wait -= delta
	if _hint_wait <= 0.0:
		_hint_wait = 2.0
		_hint()


func _work_hand(delta: float) -> void:
	if hand == null:
		return
	if hand_progress == 0.0 and refusal(hand) != "" or not _player.is_alive():
		stop_hand()
		return
	hand_progress += delta / maxf(hand.seconds, 0.05)
	if hand_progress < 1.0:
		return
	hand_progress = 0.0
	if not _player.state.try_pay(hand.cost):
		stop_hand()
		return
	var recipe := hand
	hand_left -= 1
	if hand_left <= 0:
		hand = null
	_player.state.add_to_satchel(recipe.output, recipe.count)
	_try_on(recipe.output)
	if _player.is_local:
		Events.item_gained.emit(recipe.output, recipe.count)
	made.emit(recipe.output, recipe.count, recipe)
	changed.emit()


## Đồ mặc đầu tiên cho một chỗ còn trống thì mặc luôn.
func _try_on(id: StringName) -> void:
	var gear := GearCatalog.find(id)
	if gear and not _player.state.worn.has(gear.slot):
		_player.state.wear(id)


func _work_shop(shop: Dictionary, delta: float) -> void:
	if shop.queue.is_empty():
		return
	var at := Vector3(shop.at[0], shop.at[1], shop.at[2])
	if not is_hot(StringName(shop.station), at):
		return
	var job: Array = shop.queue[0]
	var recipe := RecipeCatalog.find(StringName(job[0]))
	job[2] = float(job[2]) + delta / maxf(recipe.seconds, 0.05)
	if job[2] < 1.0:
		return
	job[2] = 0.0
	job[1] = int(job[1]) - 1
	var id := String(recipe.output)
	shop.done[id] = int(shop.done.get(id, 0)) + recipe.count
	if job[1] <= 0:
		shop.queue.pop_front()
	made.emit(recipe.output, recipe.count, recipe)
	changed.emit()


func _hint() -> void:
	for id in HINTS:
		if id in _hinted or _player.state.count_of(id) > 0:
			continue
		if _player.state.can_afford(RecipeCatalog.find(id).cost):
			_hinted.append(id)
			Events.notice.emit(HINTS[id])
			return


func _shop_at(at: Vector3) -> Dictionary:
	for shop: Dictionary in _state.workshops:
		if Vector3(shop.at[0], shop.at[1], shop.at[2]).distance_to(at) < SAME_SPOT:
			return shop
	return {}


func _open_shop(kind: StringName, at: Vector3) -> Dictionary:
	var shop := _shop_at(at)
	if shop.is_empty():
		shop = {"at": [at.x, at.y, at.z], "station": String(kind), "queue": [], "done": {}}
		_state.workshops.append(shop)
	return shop


func _tidy(shop: Dictionary) -> void:
	if shop.queue.is_empty() and shop.done.is_empty():
		_state.workshops.erase(shop)


func _hand_over(goods: Dictionary) -> void:
	for id: Variant in goods:
		_player.state.add_to_satchel(StringName(id), int(goods[id]))
		if _player.is_local:
			Events.item_gained.emit(StringName(id), int(goods[id]))


## Trạm bị gỡ hay sập: trả lại cả đồ đã xong lẫn vật liệu của mẻ dở.
func _on_structure_removed(_id: StringName, at: Vector3) -> void:
	var shop := _shop_at(at)
	if shop.is_empty() or _player == null:
		return
	var goods: Dictionary = shop.done.duplicate()
	for job: Array in shop.queue:
		var recipe := RecipeCatalog.find(StringName(job[0]))
		for id in recipe.cost:
			goods[String(id)] = int(goods.get(String(id), 0)) + recipe.cost[id] * int(job[1])
	_state.workshops.erase(shop)
	_hand_over(goods)
	changed.emit()



