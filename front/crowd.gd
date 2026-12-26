class_name Crowd extends Node3D
## Draws the swarm: near bugs with many triangles, far ones with few, those outside the picture not at all (shaders/crowd.glsl).
## Stands in for the Horde's own drawing and only reads its picture data.

const NEAR := 42.0                   # m, at the tactical camera's 45 degrees
const MIDDLE := 120.0
const HIGH := 180.0                  # camera height from which far bugs throw no shadow: the sun's shadows end 260 m from the camera (scripts/main.gd)
const ROOM := [30000, 90000]         # places in the first two lists; what does not fit is drawn one step simpler
var horde: Horde
var lists: Array[MultiMeshInstance3D] = []
var _rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _set: RID
var _par: RID
var _cmd: Array[RID] = []
var shown := PackedInt32Array([0, 0, 0, 0, 0, 0])     # tests only, see count()

func setup(h: Horde, meshes: Array, mats: Array) -> void:      # near, middle, far; the same for the termagants
	horde = h; h.visible = false
	for l in 6:
		var mm := MultiMesh.new(); var size_: int = ROOM[l % 3] if l % 3 < 2 else h.n
		RenderingServer.multimesh_allocate_data(mm.get_rid(), size_, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		mm.mesh = meshes[l]; mm.custom_aabb = h.multimesh.custom_aabb
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[l]; add_child(mi); lists.append(mi)
	RenderingServer.call_on_render_thread(_init_gpu)

func _init_gpu() -> void:
	_rd = RenderingServer.get_rendering_device(); _shader = _rd.shader_create_from_spirv((load("res://shaders/crowd.glsl") as RDShaderFile).get_spirv()); _pipe = _rd.compute_pipeline_create(_shader)
	_par = _rd.storage_buffer_create(128); var bufs: Array[RID] = [RenderingServer.multimesh_get_buffer_rd_rid(horde.multimesh.get_rid())]
	for l in lists.slice(0, 3): bufs.append(RenderingServer.multimesh_get_buffer_rd_rid(l.multimesh.get_rid()))
	for l in lists: _cmd.append(RenderingServer.multimesh_get_command_buffer_rd_rid(l.multimesh.get_rid()))
	bufs.append_array(_cmd.slice(0, 3)); bufs.append(_par); for l in lists.slice(3): bufs.append(RenderingServer.multimesh_get_buffer_rd_rid(l.multimesh.get_rid()))
	bufs.append_array(_cmd.slice(3)); var us: Array[RDUniform] = []
	for i in bufs.size(): var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(bufs[i]); us.append(u)
	_set = _rd.uniform_set_create(us, _shader, 0)

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null or not is_visible_in_tree(): return
	var a := PackedVector4Array(); for p in cam.get_frustum(): a.append(Vector4(p.normal.x, p.normal.y, p.normal.z, p.d))
	var o := cam.global_position; for l: int in [2, 5]: lists[l].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if o.y > HIGH else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	a.append(Vector4(o.x, o.y, o.z, tan(deg_to_rad(cam.fov * 0.5)) / tan(deg_to_rad(22.5)))); a.append(Vector4(NEAR, MIDDLE, ROOM[0], ROOM[1]))
	RenderingServer.call_on_render_thread(_sort.bind(a.to_byte_array()))

func _sort(data: PackedByteArray) -> void:
	_rd.buffer_update(_par, 0, data.size(), data); var cl := _rd.compute_list_begin(); _rd.compute_list_bind_compute_pipeline(cl, _pipe); _rd.compute_list_bind_uniform_set(cl, _set, 0)
	for mode in 3: _rd.compute_list_set_push_constant(cl, PackedInt32Array([mode, horde.n, 0, 0]).to_byte_array(), 16); _rd.compute_list_dispatch(cl, ceili(horde.n / 64.0) if mode == 1 else 1, 1, 1); _rd.compute_list_add_barrier(cl)
	_rd.compute_list_end()

## Tests: how many of each are drawn; a frame or two late.
func count() -> void:
	RenderingServer.call_on_render_thread(func() -> void: for l in 6: _rd.buffer_get_data_async(_cmd[l], func(d: PackedByteArray) -> void: shown[l] = d.decode_u32(4)))

func _exit_tree() -> void:
	if _rd: for r in [_set, _pipe, _shader, _par]: if r.is_valid(): _rd.free_rid(r)
