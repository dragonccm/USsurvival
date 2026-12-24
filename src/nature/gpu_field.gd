class_name GpuField
extends RefCounted
## Một ô lưới 256x256 đi theo người chơi, tính bằng compute shader: gợn nước hoặc cỏ bị đè.
## Kết quả đọc từ biến shader toàn cục <name>_map, <name>_at. Không có GPU (test) thì đứng im.

const SIDE := 256
const SPLATS := 32

var cell := 0.125 ## m mỗi ô

var _name: String
var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _maps: Array[RID] = [RID(), RID()]
var _sets: Array[RID] = [RID(), RID()] ## 0: A -> B, 1: B -> A
var _buffer: RID
var _shown := Texture2DRD.new()
var _corner := Vector2i.ZERO ## góc cửa sổ, tính theo ô
var _splats := PackedVector4Array()


func _init(p_name: String, p_cell: float, code: RDShaderFile) -> void:
	_name = p_name
	cell = p_cell
	_device = RenderingServer.get_rendering_device()
	if _device:
		RenderingServer.call_on_render_thread(_build.bind(code))


func is_ready() -> bool:
	return _pipeline.is_valid()


func reach() -> float:
	return SIDE * cell * 0.5


func corner() -> Vector2:
	return Vector2(_corner) * cell


## Một vết chạm trong bước kế tiếp.
func touch(at: Vector3, radius: float, strength: float) -> void:
	if _splats.size() < SPLATS:
		_splats.append(Vector4(at.x, at.z, radius, strength))


## Tính một nhịp (luôn đủ hai bước để kết quả nằm lại đúng tấm đang được vẽ).
func step(center: Vector3, rain: float, keep: float) -> void:
	if not is_ready():
		_splats.clear()
		return
	var want := Vector2i((Vector2(center.x, center.z) / cell).round()) - Vector2i.ONE * (SIDE / 2)
	var shift := want - _corner
	_corner = want
	var data := PackedVector4Array()
	for s in _splats:
		data.append(Vector4(s.x / cell - want.x - 0.5, s.y / cell - want.y - 0.5, maxf(s.z / cell, 0.9), s.w))
	_splats.clear()
	RenderingServer.call_on_render_thread(_run.bind(shift, want, data, rain, randf() * 700.0, keep))
	var origin := corner()
	RenderingServer.global_shader_parameter_set(StringName(_name + "_at"), Vector4(origin.x, origin.y, 1.0 / (SIDE * cell), cell))


func free_all() -> void:
	RenderingServer.global_shader_parameter_set(StringName(_name + "_at"), Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(StringName(_name + "_map"), preload("res://shaders/textures/nature_none.png").get_rid())
	if _device:
		RenderingServer.call_on_render_thread(_release)


func _build(code: RDShaderFile) -> void:
	_shader = _device.shader_create_from_spirv(code.get_spirv())
	if not _shader.is_valid():
		return
	var format := RDTextureFormat.new()
	format.width = SIDE
	format.height = SIDE
	format.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
	format.usage_bits = (RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
			| RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT)
	for i in 2:
		_maps[i] = _device.texture_create(format, RDTextureView.new())
		_device.texture_clear(_maps[i], Color(0, 0, 0, 0), 0, 1, 0, 1)
	_buffer = _device.storage_buffer_create(SPLATS * 16)
	for i in 2:
		var uniforms: Array[RDUniform] = []
		for part in 3:
			var uniform := RDUniform.new()
			uniform.binding = part
			uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER if part == 2 else RenderingDevice.UNIFORM_TYPE_IMAGE
			uniform.add_id(_buffer if part == 2 else _maps[(i + part) % 2])
			uniforms.append(uniform)
		_sets[i] = _device.uniform_set_create(uniforms, _shader, 0)
	_shown.texture_rd_rid = _maps[0]
	RenderingServer.global_shader_parameter_set(StringName(_name + "_map"), _shown.get_rid())
	_pipeline = _device.compute_pipeline_create(_shader)


func _run(shift: Vector2i, origin: Vector2i, data: PackedVector4Array, rain: float, seed: float, keep: float) -> void:
	if not _pipeline.is_valid():
		return
	if not data.is_empty():
		var bytes := data.to_byte_array()
		_device.buffer_update(_buffer, 0, bytes.size(), bytes)
	for i in 2:
		var push := PackedByteArray()
		push.resize(32)
		var slide := shift if i == 0 else Vector2i.ZERO
		push.encode_s32(0, slide.x)
		push.encode_s32(4, slide.y)
		push.encode_s32(8, origin.x)
		push.encode_s32(12, origin.y)
		push.encode_s32(16, data.size() if i == 0 else 0)
		push.encode_float(20, rain if i == 0 else 0.0)
		push.encode_float(24, seed)
		push.encode_float(28, keep)
		var list := _device.compute_list_begin()
		_device.compute_list_bind_compute_pipeline(list, _pipeline)
		_device.compute_list_bind_uniform_set(list, _sets[i], 0)
		_device.compute_list_set_push_constant(list, push, push.size())
		_device.compute_list_dispatch(list, SIDE / 8, SIDE / 8, 1)
		_device.compute_list_end()


func _release() -> void:
	_pipeline = RID()
	_shown.texture_rd_rid = RID()
	for rid: RID in _maps + [_buffer, _shader]: # uniform set và pipeline đi theo chúng
		if rid.is_valid():
			_device.free_rid(rid)
