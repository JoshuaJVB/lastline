class_name Swarm extends MultiMeshInstance3D
## CPU handle on shaders/swarm.glsl. Everything read back is a few frames late.

const CW := 113
const CH := 90
var n := 24000                       # places, half of them per side
var coarse := PackedInt32Array()
var targets := PackedVector4Array()  # the bug each man would shoot at, w 0 = none in sight
var out := PackedInt32Array()        # see Out in the shader
var vis := PackedInt32Array()        # which guns see each 2 m cell
var time := 0.0
var spawn_p := Vector2.ZERO
var rush := Vector2.ZERO
var blasts: Array[Vector4] = []
var nodes := PackedVector4Array()
var guns := PackedVector4Array()     # 2 per gun
var men := PackedVector4Array()
var rays := PackedVector4Array()     # 2 per ray
var shots: Array = []                # what the caller wants to know again with each ray's result
var on_shots := Callable()           # (shots, distances; < 0 = hit nothing)
var guns_changed := true
var prefill := 0.045

var _rd: RenderingDevice
var _buf: Array[RID] = []
var _pipe: RID
var _set: RID
var _shader: RID
var _frame := 0
var _busy := false

func setup(field: Field) -> void:
	coarse.resize(CW * CH); out.resize(872); targets.resize(128); nodes.resize(4)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = Shapes.xeno(); mm.instance_count = n; mm.custom_aabb = AABB(Vector3(-450, -20, -500), Vector3(900, 80, 740))
	multimesh = mm; material_override = Shapes.mat("res://shaders/xeno.gdshader")
	RenderingServer.call_on_render_thread(_init_gpu.bind(field))

func _init_gpu(field: Field) -> void:
	_rd = RenderingServer.get_rendering_device()
	_shader = _rd.shader_create_from_spirv((load("res://shaders/swarm.glsl") as RDShaderFile).get_spirv()); _pipe = _rd.compute_pipeline_create(_shader)
	var c := Field.GW * Field.GH
	_buf = [_mk(n * 64), RenderingServer.multimesh_get_buffer_rd_rid(multimesh.get_rid()), _mk(c * 4), _mk(c * 4), _mk(c * 4, field.flags.to_byte_array()),
		_mk(CW * CH * 4), _mk(field.height.size() * 4, field.height.to_byte_array()), _mk(c * 4), _mk(4960), _mk(3488)]
	var us: Array[RDUniform] = []
	for i in _buf.size():
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(_buf[i]); us.append(u)
	_set = _rd.uniform_set_create(us, _shader, 0); _dispatch([[4, n]], 0.0)

func _mk(bytes: int, data := PackedByteArray()) -> RID:
	if data.is_empty(): data.resize(bytes)
	return _rd.storage_buffer_create(bytes, data)

var taken := 0                  # bit per side: trench given up, nothing left to wait for
func step(dt: float) -> void:
	time += dt; _frame += 1
	var nr := mini(rays.size() / 2, 64); var nb := mini(blasts.size(), 32)
	var a := PackedVector4Array([Vector4(spawn_p.x, spawn_p.y, rush.x, rush.y), Vector4(guns.size() / 2, men.size(), nr, nb)])
	var pad := func(src: PackedVector4Array, size_: int) -> void: var b := src.slice(0, size_); b.resize(size_); a.append_array(b)
	pad.call(PackedVector4Array(blasts), 32); pad.call(nodes, 4); pad.call(guns, 16); pad.call(men, 128); pad.call(rays, 128)
	var sent := shots.slice(0, nr); shots = shots.slice(nr); rays = rays.slice(nr * 2); blasts.clear()
	RenderingServer.call_on_render_thread(_step_gpu.bind(dt, a.to_byte_array(), sent, guns_changed)); guns_changed = false

func _step_gpu(dt: float, data: PackedByteArray, sent: Array, look: bool) -> void:
	_rd.buffer_update(_buf[8], 0, data.size(), data)
	var c := Field.GW * Field.GH; var p := []
	if look: p.append([8, c])
	p += [[0, c], [1, n]]
	for i in 8: p.append([2, c])
	if not sent.is_empty(): p += [[5, n], [6, n]]
	p += [[7, n], [9, n], [10, 128]]; _dispatch(p, dt)
	if look: _rd.buffer_get_data_async(_buf[7], _on_vis)
	if not sent.is_empty(): _rd.buffer_get_data_async(_buf[9], _on_rays.bind(sent))
	if not _busy:
		_busy = true
		_rd.buffer_get_data_async(_buf[5], _on_coarse); _rd.buffer_get_data_async(_buf[9], _on_out)

func _on_vis(d: PackedByteArray) -> void: vis = d.to_int32_array()
func _on_coarse(d: PackedByteArray) -> void: coarse = d.to_int32_array()
func _on_out(d: PackedByteArray) -> void: out = d.to_int32_array(); targets = d.slice(1344, 3392).to_vector4_array(); _busy = false
func _on_rays(d: PackedByteArray, sent: Array) -> void:
	var r: Array[float] = []
	for i in sent.size():
		var b := d.decode_u32(576 + i * 4); r.append(-1.0 if b == 0xffffffff else b * 0.01)
	if on_shots.is_valid(): on_shots.call(sent, r)

func _dispatch(passes: Array, dt: float) -> void:
	var cl := _rd.compute_list_begin(); _rd.compute_list_bind_compute_pipeline(cl, _pipe); _rd.compute_list_bind_uniform_set(cl, _set, 0)
	for p in passes:
		var pc := PackedByteArray(); pc.resize(32); pc.encode_float(0, dt); pc.encode_float(4, time); pc.encode_u32(8, p[0]); pc.encode_u32(12, n); pc.encode_u32(16, _frame); pc.encode_float(20, prefill); pc.encode_float(28, taken)
		_rd.compute_list_set_push_constant(cl, pc, 32); _rd.compute_list_dispatch(cl, ceili(p[1] / 64.0), 1, 1); _rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()

func _exit_tree() -> void:
	if _rd == null: return
	for r in [_pipe, _set, _shader]: if r.is_valid(): _rd.free_rid(r)
	for i in _buf.size(): if i != 1: _rd.free_rid(_buf[i])

func ready_(s: int) -> int: return out[s]
func alive(s: int) -> int: return out[2 + s]
func killed(s: int) -> int: return out[4 + s]
func leaked(s: int) -> int: return out[6 + s]
func waiting(s: int) -> int: return out[8 + s]
func led(s: int) -> int: return out[10 + s]
func shocked(s: int) -> int: return out[12 + s]
