class_name Horde extends MultiMeshInstance3D
## CPU handle on shaders/horde.glsl. Everything read back is a few frames late.

const CW := 113
const CH := 180
const MEN := 1536                    # as in the shader
const NODES := 16                    # as in the shader
const GUNS := 200                    # as in the shader
const BIGS := 48                     # as in the shader
var n := 260000                      # places, the dead included; below 262144, the shader packs them in 18 bits
var coarse := PackedInt32Array()     # per 8 m cell: bugs a machine gun could hit; then every bug
var targets := PackedVector4Array()  # the bug each man would shoot at, w 0 = none in sight
var out := PackedInt32Array()        # see Out in the shader
var vis := PackedInt32Array()        # which guns see each 2 m cell
var tall := PackedInt32Array()       # how many guns can hit a Warrior standing there, +100 if riflemen can
var time := 0.0
var spawn_p := 0.0
var going := PackedFloat32Array()    # seconds into each brood's rush
var cols := PackedVector4Array()     # see col in the shader
var blasts: Array[Vector4] = []
var nodes := PackedVector4Array()    # the broods: x, z, how far they reach, alive
var bigs := PackedVector4Array()     # the big creatures: xyz, how tall (0 = not there)
var guns := PackedVector4Array()     # 2 per gun
var forts := PackedVector4Array()    # strongpoints: x, z, radius, men in it
var want := PackedVector4Array()     # per brood, for its rush: x, z, 1 storm the strongpoint there / 2 slip through there, m to either side
var men := PackedVector4Array()
var rays := PackedVector4Array()     # 2 per ray
var shots: Array = []                # what the caller wants to know again with each ray's result
var on_shots := Callable()           # (shots, distances; < 0 = hit nothing, which big creature it met or -1, how far on)
var guns_changed := true
var prefill := 0.045
var gants := 0.22                    # share of the swarm that are termagants. Ours
var aims := 0.015                    # chance that a termagant's shot hits a man in a trench 40 m away. Ours
var wide := 0.0                      # half the width of the test field, 0 = the whole front, below 0 = open ground (scarp/)
var darts: MultiMeshInstance3D       # their shots, written by the shader
const DARTS := 4096                  # as in the shader
const OUT := 39104 + MEN * 8 + 16

var _rd: RenderingDevice
var _buf: Array[RID] = []
var _pipe: RID
var _set: RID
var _shader: RID
var _frame := 0
var _busy := false
var _known := false                  # open ground: what every way costs has been worked out
var _slice := -1                     # which part of the look around is next, -1 = none under way
const SLICES := 4                   # as in the shader
const FIGHT_Z := 150.0               # as in the shader

func setup(field: Field) -> void:
	coarse.resize(CW * CH * 2); out.resize(OUT / 4); targets.resize(MEN); cols.resize(226); nodes.resize(NODES); going.resize(NODES); bigs.resize(BIGS); forts.resize(8); want.resize(NODES)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = Shapes.xeno(); mm.instance_count = n; mm.custom_aabb = AABB(Vector3(-450, -20, -500), Vector3(900, 80, 1460))
	multimesh = mm; material_override = Shapes.mat("res://shaders/xeno.gdshader")
	var dm := MultiMesh.new(); RenderingServer.multimesh_allocate_data(dm.get_rid(), DARTS, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true); dm.mesh = Battle._glob(); dm.custom_aabb = mm.custom_aabb
	darts = MultiMeshInstance3D.new(); darts.multimesh = dm; darts.material_override = Shapes.mat("res://shaders/spit.gdshader"); darts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; get_parent().add_child(darts)
	RenderingServer.call_on_render_thread(_init_gpu.bind(field))

func _init_gpu(field: Field) -> void:
	_rd = RenderingServer.get_rendering_device()
	_shader = _rd.shader_create_from_spirv((load("res://shaders/horde.glsl") as RDShaderFile).get_spirv()); _pipe = _rd.compute_pipeline_create(_shader)
	var c := Field.GW * Land.ROWS
	_buf = [_mk(n * 64), RenderingServer.multimesh_get_buffer_rd_rid(multimesh.get_rid()), _mk(c * 4), _mk(c * 4), _mk(c * 4, field.flags.to_byte_array()),
		_mk(CW * CH * 8), _mk(field.height.size() * 4, field.height.to_byte_array()), _mk(c * 20), _mk(41472 + (GUNS - 96) * 32), _mk(OUT), RenderingServer.multimesh_get_buffer_rd_rid(darts.multimesh.get_rid())]
	var us: Array[RDUniform] = []
	for i in _buf.size():
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(_buf[i]); us.append(u)
	_set = _rd.uniform_set_create(us, _shader, 0); _dispatch([[4, n]], 0.0)

func _mk(bytes: int, data := PackedByteArray()) -> RID:
	if data.is_empty(): data.resize(bytes)
	return _rd.storage_buffer_create(bytes, data)

func step(dt: float) -> void:
	time += dt; _frame += 1
	var nr := mini(rays.size() / 2, 256); var nb := mini(blasts.size(), 32)
	var a := PackedVector4Array([Vector4(spawn_p, gants, aims, wide), Vector4(guns.size() / 2, men.size(), nr, nb)])
	var pad := func(src: PackedVector4Array, size_: int) -> void: var b := src.slice(0, size_); b.resize(size_); a.append_array(b)
	pad.call(PackedVector4Array(blasts), 32); pad.call(nodes, NODES); for k in NODES / 4: a.append(Vector4(going[k * 4], going[k * 4 + 1], going[k * 4 + 2], going[k * 4 + 3]))
	pad.call(guns, GUNS * 2); pad.call(men, MEN); pad.call(rays, 512); pad.call(cols, 226); pad.call(forts, 8); pad.call(want, NODES); pad.call(bigs, BIGS)
	var sent := shots.slice(0, nr); shots = shots.slice(nr); rays = rays.slice(nr * 2); blasts.clear()
	RenderingServer.call_on_render_thread(_step_gpu.bind(dt, a.to_byte_array(), sent, guns_changed)); guns_changed = false

func _step_gpu(dt: float, data: PackedByteArray, sent: Array, look: bool) -> void:
	_rd.buffer_update(_buf[8], 0, data.size(), data)
	var c := Field.GW * Land.ROWS; var band := Field.GW * (int((FIGHT_Z + 500.0) / 2.0) + 1); var p := []; var done := false; var first := vis.is_empty() and _slice < 1; if wide < 0.0: band = c
	if look and _slice < 0: _slice = 0
	if vis.is_empty() and _slice == 0: for s in SLICES: p.append([8, band, s]); done = s == SLICES - 1      # the first look is a whole one
	elif _slice >= 0: p.append([8, band, _slice]); _slice += 1; done = _slice == SLICES
	if done: _slice = -1
	p += [[0, c], [1, n]]
	if wide < 0.0 and first and not _known:
		_known = true
		for i in 1600: p.append([2, band])      # every way has to be known before the first step
		p.append([14, c])
	if wide < 0.0 and men.size(): p.append([13, MEN])
	for i in 8: p.append([2, band])
	if not sent.is_empty(): p += [[5, n], [12, 256], [6, n]]
	p += [[7, n], [9, n], [11, BIGS], [10, MEN]]; _dispatch(p, dt)
	if done: _rd.buffer_get_data_async(_buf[7], _on_vis, 0, c * 4); _rd.buffer_get_data_async(_buf[7], _on_tall, c * 16, c * 4)
	if not sent.is_empty(): _rd.buffer_get_data_async(_buf[9], _on_rays.bind(sent))
	if not _busy:
		_busy = true
		_rd.buffer_get_data_async(_buf[5], _on_coarse); _rd.buffer_get_data_async(_buf[9], _on_out)

func _on_vis(d: PackedByteArray) -> void: vis = d.to_int32_array()
func _on_tall(d: PackedByteArray) -> void: tall = d.to_int32_array()
func _on_coarse(d: PackedByteArray) -> void: coarse = d.to_int32_array()
func _on_out(d: PackedByteArray) -> void: out = d.to_int32_array(); targets = d.slice(14528, 39104).to_vector4_array(); _busy = false
func _on_rays(d: PackedByteArray, sent: Array) -> void:
	var r: Array[float] = []; var who: Array[int] = []; var at: Array[float] = []
	for i in sent.size():
		var b := d.decode_u32((1584 + i) * 4); r.append(-1.0 if b == 0xffffffff else b * 0.01); b = d.decode_u32((1840 + i) * 4); who.append(-1 if b == 0xffffffff else b & 255); at.append((b >> 8) * 0.01)
	if on_shots.is_valid(): on_shots.call(sent, r, who, at)

var prof := {}                       # tests only: ms per shader pass
var prof_on := false
func _timed(passes: Array, dt: float) -> void:
	var last := 0
	for i in _rd.get_captured_timestamps_count():
		var nm := _rd.get_captured_timestamp_name(i); var at := _rd.get_captured_timestamp_gpu_time(i)
		if nm.begins_with("h") and nm.substr(1).is_valid_int() and nm != "h99": var e: Array = prof.get_or_add(nm, [0.0, 0]); e[0] += (at - last) / 1e6; e[1] += 1
		last = at
	prof_on = false; _rd.capture_timestamp("h99")
	for p in passes: _dispatch([p], dt); _rd.capture_timestamp("h%d" % p[0])
	prof_on = true

func _dispatch(passes: Array, dt: float) -> void:
	if prof_on: _timed(passes, dt); return
	var cl := _rd.compute_list_begin(); _rd.compute_list_bind_compute_pipeline(cl, _pipe); _rd.compute_list_bind_uniform_set(cl, _set, 0)
	for p in passes:
		var pc := PackedByteArray(); pc.resize(32); pc.encode_float(0, dt); pc.encode_float(4, time); pc.encode_u32(8, p[0]); pc.encode_u32(12, n); pc.encode_u32(16, _frame); pc.encode_float(20, prefill); pc.encode_float(24, p[2] if p.size() > 2 else 0.0); pc.encode_float(28, 0.0)
		_rd.compute_list_set_push_constant(cl, pc, 32); _rd.compute_list_dispatch(cl, ceili(p[1] / 64.0), 1, 1); _rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()

func _exit_tree() -> void:
	if _rd == null: return
	for r in [_pipe, _set, _shader]: if r.is_valid(): _rd.free_rid(r)
	for i in _buf.size(): if i != 1 and i != 10: _rd.free_rid(_buf[i])

func ready_() -> int: return out[0]
func alive() -> int: return out[1]
func killed() -> int: return out[2]
func leaked() -> int: return out[3]
func waiting(q: int) -> int: return out[8 + q]
func led(q: int) -> int: return out[24 + q]
func why() -> PackedInt32Array: return out.slice(40, 48)      # deaths by machine gun, rifle, shell; +4 for led bugs
func blows() -> PackedInt32Array: return out.slice(48, 48 + MEN)
func pelt() -> PackedInt32Array: return out.slice(9776, 9776 + MEN)      # termagants' shots that hit each man
func whizz() -> PackedInt32Array: return out.slice(9776 + MEN, 9776 + MEN * 2)      # and that went close past him
func gants_alive() -> int: return out[9776 + MEN * 2]
func gants_shots() -> int: return out[9777 + MEN * 2]
func gants_standing() -> int: return out[9778 + MEN * 2]
