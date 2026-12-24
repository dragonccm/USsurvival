extends SceneTree
## Kiểm tra asset sau khi Godot nhập: tam giác, bộ lọc, clip, vòng lặp, xương, hướng mặt, vận tốc chân, hướng khiên và tên.
## tools/dev/gd.sh -s res://tools/blender/check_import.gd

const MODELS := "res://assets/models/"
const BUDGET := {
	"viking": 22000, "draugr": 2200, "skeleton_archer": 2200, "ice_wolf": 1500, "axe": 400, "staff": 400, "shield": 400, "arrow": 80,
	"hearth": 700, "shelter": 1600, "furs": 500, "table": 500, "trophy": 700,
	"food_meat": 200, "food_honey": 200, "food_soup": 200, "food_mead": 200, "food_mushroom": 200,
}
## clip -> độ dài giây; âm nghĩa là clip lặp.
const RIGS := {
	"viking": {
		"bones": ["hand_r", "hand_l", "head", "chest", "hips"], "toe": "foot_r",
		"clips": {"idle": -4.0, "walk": -0.7, "run": -0.62, "sprint": -0.52, "fall": -1.0, "swim": -1.3, "jump": 0.4, "land": 0.48,
			"attack": 1.2, "attack_2": 1.2, "attack_3": 1.44, "chop": 1.04, "chop_2": 1.04, "chop_3": 1.3, "parry": 0.44, "guard_break": 1.3,
			"stagger": 0.96, "death_back": 1.4, "wake": 2.3, "gather": 1.06, "use": 1.0, "idle_3": 6.4},
		"gaits": [["walk", 2.2, 0.52], ["run", 5.0, 0.30], ["sprint", 7.6, 0.24]],
	},
	"draugr": {
		"bones": ["hand_r", "hand_l", "head"], "toe": "foot_r",
		"clips": {"idle": -3.0, "walk": -1.1, "run": -0.7, "attack": 1.3, "attack_2": 1.4, "hurt": 0.4, "stagger": 2.2, "rise": 2.4, "death": 1.8},
		"gaits": [["walk", 1.3, 0.58], ["run", 4.0, 0.33]],
	},
	"skeleton_archer": {
		"bones": ["hand_r", "hand_l", "head", "arrow", "bowstring"], "toe": "foot_r",
		"clips": {"idle": -3.0, "walk": -1.0, "run": -0.66, "aim": -1.6, "draw": 0.9, "shoot": 0.6, "hurt": 0.4, "stagger": 2.2, "death": 1.6},
		"gaits": [["walk", 1.3, 0.58], ["run", 4.0, 0.33]],
	},
	"ice_wolf": {
		"bones": ["head", "jaw", "hips"], "toe": "",
		"clips": {"idle": -2.4, "walk": -0.76, "run": -0.44, "attack": 0.7, "hurt": 0.36, "howl": 2.4, "death": 1.4},
		"gaits": [["walk", 1.5, 0.62], ["run", 7.0, 0.23]],
	},
}
## Khung cuối clip trước phải trùng khung đầu clip sau.
const CHAINS := [["skeleton_archer", "draw", "aim"], ["skeleton_archer", "aim", "shoot"]]

var _errors := 0


func _init() -> void:
	await process_frame
	for model: String in BUDGET:
		_expect(ResourceLoader.exists(MODELS + model + ".glb"), "thiếu " + model)
	for file in DirAccess.get_files_at(MODELS):
		if file.ends_with(".glb"):
			_check_model(file)
	for model: String in RIGS:
		_check_rig(model, RIGS[model])
	_check_arrow_line()
	print("LOI: %d" % _errors)
	quit(1 if _errors else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _check_model(file: String) -> void:
	var root := (load(MODELS + file) as PackedScene).instantiate()
	var total := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var info := PackedStringArray()
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var tex := mat.albedo_texture
			var tris: int = mi.mesh.surface_get_array_index_len(i) / 3
			total += tris
			info.append("%s:%d tri %dpx phat_sang=%s" % [mat.resource_name, tris, tex.get_width(), mat.emission_enabled])
			_expect(mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, file + " bộ lọc")
			_expect(tex.get_image().has_mipmaps(), file + " thiếu mipmap")
			if mat.resource_name in ["leaves", "spirit"]:
				_expect(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, file + " alpha scissor")
			if mat.resource_name in ["spirit", "ember", "eyes"]:
				_expect(mat.emission_enabled, file + " phải phát sáng")
		print("%s/%s %s | %s" % [file, mi.name, mi.get_aabb(), " ; ".join(info)])
	var id := file.get_basename()
	if BUDGET.has(id):
		_expect(total <= BUDGET[id], "%s vượt ngân sách: %d/%d" % [id, total, BUDGET[id]])
	root.free()


func _check_rig(model: String, spec: Dictionary) -> void:
	var root := (load(MODELS + model + ".glb") as PackedScene).instantiate()
	get_root().add_child(root)
	var sk := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	print("%s skeleton=%s player=%s xuong=%d" % [model, root.get_path_to(sk), root.get_path_to(ap), sk.get_bone_count()])
	for b: String in spec.bones:
		_expect(sk.find_bone(b) >= 0, "%s thiếu xương %s" % [model, b])
	_check_facing(model, sk, spec.toe)
	for clip: String in spec.clips:
		_expect(ap.has_animation(clip), "%s thiếu clip %s" % [model, clip])
		if ap.has_animation(clip):
			_check_clip(model, ap.get_animation(clip), clip, spec.clips[clip])
	for g: Array in spec.gaits:
		_check_foot_slide(model, sk, ap, g[0], g[1], g[2])
	for c: Array in CHAINS:
		if c[0] == model:
			var gap := _pose_gap(sk, ap, c[1], c[2])
			_expect(gap < 0.01, "%s: %s -> %s lệch %.3f m" % [model, c[1], c[2], gap])
	root.free()


func _check_facing(model: String, sk: Skeleton3D, toe: String) -> void:
	var rest := func(b: String) -> Transform3D: return sk.global_transform * sk.get_bone_global_rest(sk.find_bone(b))
	if toe.is_empty():
		_expect(rest.call("head").origin.z < rest.call("hips").origin.z - 0.5, model + " đầu phải hướng -Z")
		return
	var foot: Transform3D = rest.call(toe)
	_expect((foot * Vector3(0, 0.1, 0) - foot.origin).z < -0.05, model + " mũi giày phải hướng -Z")
	_expect(rest.call("hand_r").origin.x > 0.3, model + " tay phải phải ở +X")


func _check_clip(model: String, a: Animation, clip: String, want: float) -> void:
	_expect(absf(a.length - absf(want)) < 0.011, "%s/%s dài %.3f, cần %.2f" % [model, clip, a.length, absf(want)])
	_expect((a.loop_mode == Animation.LOOP_LINEAR) == (want < 0.0), "%s/%s cờ lặp sai" % [model, clip])
	if want > 0.0:
		return
	var gap := 0.0
	for t in a.get_track_count():
		var p: Variant = a.track_get_key_value(t, 0)
		var q: Variant = a.track_get_key_value(t, a.track_get_key_count(t) - 1)
		gap = maxf(gap, p.angle_to(q) if p is Quaternion else (p as Vector3).distance_to(q))
	_expect(gap < 0.002, "%s/%s khung đầu/cuối lệch %.4f" % [model, clip, gap])


func _pose(sk: Skeleton3D, ap: AnimationPlayer, clip: String, t: float) -> Array[Transform3D]:
	ap.play(clip)
	ap.seek(t, true)
	var out: Array[Transform3D] = []
	for b in sk.get_bone_count():
		out.append(sk.global_transform * sk.get_bone_global_pose(b))
	return out


func _pose_gap(sk: Skeleton3D, ap: AnimationPlayer, from: String, to: String) -> float:
	var a := _pose(sk, ap, from, ap.get_animation(from).length - 0.0001)
	var b := _pose(sk, ap, to, 0.0)
	var gap := 0.0
	for i in a.size():
		gap = maxf(gap, a[i].origin.distance_to(b[i].origin))
	return gap


## Trong nửa đầu pha trụ, mắt cá phải phải lùi (+Z) đúng bằng tốc độ di chuyển.
func _check_foot_slide(model: String, sk: Skeleton3D, ap: AnimationPlayer, clip: String, speed: float, stance: float) -> void:
	var span := ap.get_animation(clip).length * stance
	var foot := sk.find_bone("foot_r" if model != "ice_wolf" else "hind_foot_r")
	var z0 := _pose(sk, ap, clip, span * 0.2)[foot].origin.z
	var z1 := _pose(sk, ap, clip, span * 0.5)[foot].origin.z
	var measured := (z1 - z0) / (span * 0.3)
	print("  %s/%s: van toc chan tru %.2f m/s (can %.2f)" % [model, clip, measured, speed])
	_expect(absf(measured - speed) < speed * 0.08, "%s/%s trượt chân %.2f" % [model, clip, measured])


## Khi ngắm, tên bay về -Z, đi sát tay cầm cung và đuôi nằm trên dây.
func _check_arrow_line() -> void:
	var root := (load(MODELS + "skeleton_archer.glb") as PackedScene).instantiate()
	get_root().add_child(root)
	var sk := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for at: Array in [["aim", 0.4], ["shoot", 0.08]]:
		var pose := _pose(sk, ap, at[0], at[1])
		var arrow := pose[sk.find_bone("arrow")].orthonormalized()
		var nock := arrow * Vector3(0, 0, 0.72)
		var dir := -arrow.basis.z
		var grip := pose[sk.find_bone("hand_l")].origin
		var off := (grip - nock).cross(dir).length()
		var slack := nock.distance_to(pose[sk.find_bone("bowstring")].origin)
		print("  %s: huong ten %s, cach tay cung %.3f m, duoi ten cach day %.3f m" % [at[0], dir, off, slack])
		_expect(dir.z < -0.97, "%s: tên phải hướng -Z" % at[0])
		_expect(off < 0.06 and slack < 0.03, "%s: tên lệch cung" % at[0])
	root.free()
