class_name WeaponCatalog
extends RefCounted
## Đồ cầm tay. Rìu râu luôn có sẵn, những món khác phải nằm trong túi.

const DIR := "res://data/weapons/%s.tres"
const BASE := &"axe"


## Id lạ thì trả về rìu râu: tay người chơi không bao giờ trống.
static func find(id: StringName) -> WeaponDef:
	return load(DIR % (id if ItemCatalog.TOOLS.has(id) else BASE)) as WeaponDef
