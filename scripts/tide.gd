class_name Tide extends MultiMeshInstance3D
## CPU handle on the GPU tide (shaders/tide.glsl). Counts come back a few frames late, without stalling.

const CW := 113
const CH := 90
const PHI_PASSES := 12

var n := 200000
var coarse := PackedInt32Array()
var alive := 0
var ready_count := 0
var killed := 0
var leaked := 0
var corpses := 0
var spawn_p := 0.0
var prefill := 0.6
var fire := PackedFloat32Array()
var blasts: Array[Vector4] = []
var time := 0.0
var bolt_kills := 0
var bolt_waste := 0
# Squad exchange. Marines go up every step; contacts, targets and shot results come back a few frames late.
var marines := PackedVector4Array()
var shots := PackedVector4Array()
var impacts := PackedVector4Array()
var on_hit := Callable()                 # (id, agent, pos, vel, kind 1 hit / 0 miss / -1 no target)
var contact: Array[Vector4] = []         # push x, push z, bodies touching, deepest overlap (m)
var tpos: Array[Vector4] = []
var harm := PackedFloat32Array()         # total damage done to each marine so far
var hurt := 0.8                          # health a small one's blow takes (a big one takes 8 times that)
var hunters := PackedInt32Array()

# The hive: 3 vec4 per synapse creature (see Nodes in tide.glsl); null = the old leaderless tide.
var hive: Hive
var nodes := PackedVector4Array()
var led := PackedInt32Array()             # bugs following each creature
var linked := 0
var shocked := 0
var feral := 0

var _rd: RenderingDevice
var _buf: Array[RID] = []
var _pipe: RID
var _set: RID
var _shader: RID
var _frame := 0
var _pending := 0
var _flags_dirty := false
var _field: Field

func setup(field: Field, count: int) -> void:
	_field = field; n = count; ready_count = int(n * (1.0 - prefill))
	marines.resize(16); contact.resize(8); tpos.resize(8); harm.resize(8); hunters.resize(8)
	nodes.resize(48); led.resize(32)
	coarse.resize(CW * CH); fire.resize(CW * CH)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = Shapes.xeno(); mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-450, -20, -500), Vector3(900, 80, 740))
	multimesh = mm; material_override = Shapes.mat("res://shaders/xeno.gdshader")
	RenderingServer.call_on_render_thread(_init_gpu)

func _init_gpu() -> void:
	_rd = RenderingServer.get_rendering_device()
	var spirv: RDShaderSPIRV = (load("res://shaders/tide.glsl") as RDShaderFile).get_spirv()
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipe = _rd.compute_pipeline_create(_shader)
	var cells := Field.GW * Field.GH
	var phi := PackedFloat32Array(); phi.resize(cells)
	for k in cells: phi[k] = float(Field.GH - k / Field.GW)
	var far := PackedFloat32Array(); far.resize(cells); far.fill(1e5)
	_buf = [_mk(n * 64), RenderingServer.multimesh_get_buffer_rd_rid(multimesh.get_rid()), _mk(cells * 4),
		_mk(cells * 4, phi.to_byte_array()), _mk(cells * 4, _field.flags.to_byte_array()), _mk(CW * CH * 4),
		_mk(CW * CH * 4), _mk(_field.height.size() * 4, _field.height.to_byte_array()), _mk(64 * 16), _mk(32),
		_mk(256), _mk(416), _mk(16 * 32), _mk(16 * 48), _mk(64 * 16), _mk(cells * 4), _mk(n * 4), _mk(cells * 4, far.to_byte_array()), _mk(48 * 16), _mk(144)]
	var us: Array[RDUniform] = []
	for i in _buf.size():
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(_buf[i]); us.append(u)
	_set = _rd.uniform_set_create(us, _shader, 0)
	_dispatch([[4, n]], 0.0)

func _mk(bytes: int, data := PackedByteArray()) -> RID:
	if data.is_empty(): data.resize(bytes)
	return _rd.storage_buffer_create(bytes, data)

func flags_changed() -> void: _flags_dirty = true

func step(dt: float) -> void:
	time += dt; _frame += 1
	RenderingServer.call_on_render_thread(_step_gpu.bind(dt))

func _step_gpu(dt: float) -> void:
	if _flags_dirty:
		_rd.buffer_update(_buf[4], 0, _field.flags.size() * 4, _field.flags.to_byte_array()); _flags_dirty = false
	_rd.buffer_update(_buf[6], 0, fire.size() * 4, fire.to_byte_array())
	if not blasts.is_empty():
		var b := PackedVector4Array(blasts.slice(0, 64)).to_byte_array()
		_rd.buffer_update(_buf[8], 0, b.size(), b)
	var cells := Field.GW * Field.GH
	_rd.buffer_update(_buf[10], 0, 256, marines.to_byte_array())
	_rd.buffer_update(_buf[18], 0, 768, nodes.to_byte_array())
	var ns := mini(shots.size() / 2, 16); var ni := mini(impacts.size(), 64); var passes := []
	if ns > 0:
		var sb := shots.slice(0, ns * 2).to_byte_array(); _rd.buffer_update(_buf[12], 0, sb.size(), sb)
		var cl := PackedByteArray(); cl.resize(16 * 48); cl.fill(255); _rd.buffer_update(_buf[13], 0, cl.size(), cl)
		passes += [[5, n], [6, 64]]
	if ni > 0:
		var ib := impacts.slice(0, ni).to_byte_array(); _rd.buffer_update(_buf[14], 0, ib.size(), ib)
		passes.append([7, 64])
	passes += [[0, cells], [1, n]]
	for i in PHI_PASSES: passes.append([2, cells])
	if hive == null:                        # only the squad needs these
		for i in 8: passes.append([9, cells])
	passes.append([3, n]); passes.append([8, 8])
	_dispatch(passes, dt)
	blasts.clear()
	shots = shots.slice(ns * 2); impacts = impacts.slice(ni)
	if ns > 0: _rd.buffer_get_data_async(_buf[13], _on_shots.bind(ns))
	if hive == null: _rd.buffer_get_data_async(_buf[11], _on_squad)
	if _pending == 0:
		_pending = 3
		_rd.buffer_get_data_async(_buf[19], _on_nodes)
		_rd.buffer_get_data_async(_buf[5], _on_coarse)
		_rd.buffer_get_data_async(_buf[9], _on_stats)

func _on_shots(d: PackedByteArray, ns: int) -> void:
	for s in ns:
		var o := s * 48
		if on_hit.is_valid(): on_hit.call(d.decode_u32(o + 4), d.decode_u32(o + 8), Vector3(d.decode_float(o + 16), d.decode_float(o + 20), d.decode_float(o + 24)),
			Vector3(d.decode_float(o + 32), d.decode_float(o + 36), d.decode_float(o + 40)), int(d.decode_float(o + 28)))

func _on_squad(d: PackedByteArray) -> void:
	for q in 8:
		contact[q] = Vector4(d.decode_s32(q * 16) * 0.001, d.decode_s32(q * 16 + 4) * 0.001, d.decode_s32(q * 16 + 8), d.decode_s32(q * 16 + 12) * 0.001)
		harm[q] = d.decode_s32(288 + q * 16) * 0.01; hunters[q] = d.decode_s32(288 + q * 16 + 8)
		var o := 160 + q * 16
		tpos[q] = Vector4(d.decode_float(o), d.decode_float(o + 4), d.decode_float(o + 8), d.decode_float(o + 12))

func _on_coarse(d: PackedByteArray) -> void:
	coarse = d.to_int32_array(); _pending -= 1

func _on_nodes(d: PackedByteArray) -> void:
	var s := d.to_int32_array(); led = s.slice(0, 32); linked = s[32]; shocked = s[33]; feral = s[34]; _pending -= 1

func _on_stats(d: PackedByteArray) -> void:
	var s := d.to_int32_array(); alive = s[0]; ready_count = s[1]; killed = s[2]; leaked = s[3]; corpses = s[4]; bolt_kills = s[5]; bolt_waste = s[6]; _pending -= 1

func _dispatch(passes: Array, dt: float) -> void:
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	_rd.compute_list_bind_uniform_set(cl, _set, 0)
	for p in passes:
		var pc := PackedByteArray(); pc.resize(48)
		pc.encode_float(0, dt); pc.encode_float(4, time); pc.encode_u32(8, p[0]); pc.encode_u32(12, n)
		pc.encode_float(16, spawn_p); pc.encode_u32(20, mini(blasts.size(), 64)); pc.encode_u32(24, _frame); pc.encode_float(28, prefill)
		pc.encode_u32(32, mini(shots.size() / 2, 16)); pc.encode_u32(36, mini(impacts.size(), 64)); pc.encode_float(40, hurt); pc.encode_u32(44, 1 if hive else 0)
		_rd.compute_list_set_push_constant(cl, pc, 48)
		_rd.compute_list_dispatch(cl, ceili(p[1] / 64.0), 1, 1)
		_rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()

func _exit_tree() -> void:
	if _rd == null: return
	for r in [_pipe, _set, _shader]:
		if r.is_valid(): _rd.free_rid(r)
	for i in _buf.size():
		if i != 1: _rd.free_rid(_buf[i])      # 1 belongs to the MultiMesh

static func cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x + 450.0) / 8.0), 0, CW - 1), clampi(int((z + 500.0) / 8.0), 0, CH - 1))
