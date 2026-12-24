class_name ParticleStyle
extends RefCounted
## Cách một loại hạt trông và bay. Ô hình theo thứ tự trong assets/textures/vfx/particles.png (sinh bằng shaders/vfx_pack.py).

enum Tile {
	FLAME = 0, SMOKE = 4, SHARD = 8, CHIP = 9, FLAKE = 10, DIRT = 11, STREAK = 12, STAR = 13, EMBER = 14, SPLINTER = 15,
	GLOW = 16, RING = 17, LEAF = 18, CUT = 19, ARC = 20, RUNE = 24, WISP = 32, ASH = 36,
}

const OWN := Color(0, 0, 0, 0)

var tile := Tile.EMBER
var frames := 1 ## số ô liền nhau để mỗi hạt bốc ngẫu nhiên một dáng: lửa, khói, sương, tia điện có 4, rune có 8
var color := Color.WHITE
var last := OWN ## màu lúc tàn; để trống thì giữ nguyên màu
var glow := 1.0 ## 0 = bụi, khói (tối theo đêm); 1 = tự sáng
var size := Vector2(0.1, 0.02) ## đầu -> cuối đời
var life := Vector2(0.3, 0.6)
var gravity := -9.0
var drag := 1.0
var stretch := 0.0 ## >0: kéo dài theo vận tốc
var wind := 0.0


static func make(p_tile: Tile, p_color: Color, p_size: Vector2, p_life: Vector2, extra := {}) -> ParticleStyle:
	var style := ParticleStyle.new()
	style.tile = p_tile
	style.color = p_color
	style.size = p_size
	style.life = p_life
	for key: String in extra:
		style.set(key, extra[key])
	return style


## MultiMesh giữ số ở dạng nửa chính xác: chỉ đúng tới 2047, nên màu tàn gói 4-4-3 bit.
func packed_last() -> float:
	if last.a <= 0.0:
		return -1.0
	return roundf(last.r * 15.0) * 128.0 + roundf(last.g * 15.0) * 8.0 + roundf(last.b * 7.0)


func packed_tile() -> float:
	return tile + 64.0 * (frames - 1)
