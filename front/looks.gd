class_name Looks extends Node
## Only what the battle looks like: reads the battle, never changes it.
## Here: how far every man's feet have carried him, so that they do not skate whatever speed he goes at.

var b: Battle
var _was := PackedVector3Array()
var _data := PackedFloat32Array()        # per man, 4: cycles walked, speed, -, -
var _tex: ImageTexture
var _hdata := PackedFloat32Array()       # the same for the figures in _bear (second bearers and who they carry)
var _htex: ImageTexture
var _t := 0.0
const M := Garrison.MAX
const GUARD := ""          # which figures of front/figures.gd; empty = the plain ones
const BUG := "hive"
var crowd: Crowd
var _worn: Array[MultiMeshInstance3D] = []
var _guard := ""
var _far := false
const HIGH := 45.0           # m the camera is above the ground: from there on the men have fewer triangles
var _cool := PackedFloat32Array()

func setup(battle: Battle) -> void:
	b = battle; var fr := b.get_parent() as Front; _dress(fr.arg("guard", GUARD), fr.arg("bug", BUG)); _was = b.men.pos.duplicate(); _data.resize(M * 4); _cool = b.men.cool.duplicate(); _hdata.resize(maxi(b.men.hands.size() * 2, 1) * 4)
	for i in M: _data[i * 4] = fposmod(i * 0.618, 1.0)
	_tex = ImageTexture.create_from_image(_img(_data)); _htex = ImageTexture.create_from_image(_img(_hdata)); _t = b.clock
	_wear(b._men, _tex); _wear(b._bear, _htex)

func _dress(guard: String, bug: String) -> void:
	if guard != "":
		var ours := guard in Art.MEN; var mesh: Mesh = Art.mesh("guard_%s_near" % guard) if ours else Figures.man(guard).done(); var old := load("res://shaders/guard.gdshader"); var new := load("res://shaders/man.gdshader")
		for n: Node in b.get_children() + b.get_parent().get_children():
			if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == old: 
				n.multimesh.mesh = mesh
				if ours: Art.dress("guard_%s_near" % guard, n.material_override, false); _worn.append(n); _guard = guard
				else: n.material_override.shader = new
	if bug in Art.BUGS:
		var mats := []; var meshes := []
		for s in Art.STEPS: var g := ShaderMaterial.new(); var n: String = "gaunt_%s_%s" % [bug, s]; Art.dress(n, g, true); g.set_shader_parameter("tint", b.horde.material_override.get_shader_parameter("tint")); mats.append(g); meshes.append(Art.mesh(n))
		crowd = Crowd.new(); b.add_child(crowd); crowd.setup(b.horde, meshes, mats)
	elif bug != "":
		var m: ShaderMaterial = b.horde.material_override; Figures.bug_material(bug, m)
		crowd = Crowd.new(); b.add_child(crowd); crowd.setup(b.horde, [Figures.bug(bug, 0).done(), Figures.bug(bug, 1).done(), Figures.bug(bug, 2).done()], [m, m, m])

func _img(d: PackedFloat32Array) -> Image: return Image.create_from_data(d.size() / 4, 1, false, Image.FORMAT_RGBAF, d.to_byte_array())

func _wear(mm: MultiMesh, tex: Texture2D) -> void:
	for c in b.get_children():
		if c is MultiMeshInstance3D and c.multimesh == mm: var m: ShaderMaterial = c.material_override; m.set_shader_parameter("feet", tex); m.set_shader_parameter("has_feet", true)

## From high up nobody sees 1400 triangles on a man.
func _step() -> void:
	var cam := get_viewport().get_camera_3d(); if _worn.is_empty() or cam == null: return
	var p := cam.global_position; var h := p.y - b.land.ground(p.x, p.z); var far := h > HIGH * (0.92 if _far else 1.0); if far == _far: return
	_far = far; var n := "guard_%s_%s" % [_guard, "far" if far else "near"]
	for w in _worn: w.multimesh.mesh = Art.mesh(n); Art.dress(n, w.material_override, false)

func _process(_d: float) -> void:            # a child of the battle: runs after its step
	_step(); var dt := b.clock - _t; if dt <= 0.0: return
	_t = b.clock; var men := b.men; var k := 1.0 - exp(-10.0 * dt); var pos := men.pos; var st := men.state
	var cool := men.cool; var post := men.post; var posts := men.posts; var why := men.why; var calm := exp(-9.0 * dt); var lower := dt / 5.0
	for i in M:
		if st[i] == Garrison.NONE or st[i] == Garrison.DOWN: continue
		var j := i * 4; var v := _data[j + 1]; var kick := fposmod(_data[j + 3], 1.0) * calm; var up := _data[j + 2]; var job := 0.0      # up: 1 and more = just fired, sinks for 5 s
		if cool[i] > _cool[i] + 0.3: kick = 0.49; up = 2.0
		elif up > 0.0: up = maxf(up - lower, 0.0)
		_cool[i] = cool[i]
		if st[i] == Garrison.POST and post[i] >= 0 and posts[post[i]].gun >= 0: job = 2.0; up = 1.0
		_data[j + 2] = up; _data[j + 3] = job + kick
		if st[i] != Garrison.GO and v == 0.0: _was[i] = pos[i]; continue
		var e := pos[i] - _was[i]; _was[i] = pos[i]; var gone := sqrt(e.x * e.x + e.z * e.z)
		if gone > 3.0: gone = 0.0              # put somewhere else, not walked
		v += (gone / dt - v) * k; if v < 0.05: v = 0.0
		_data[j + 1] = v; _data[j] = fposmod(_data[j] + gone / (1.0 + 0.32 * v), 1.0)      # the shader works out the same step length
	for n in men.hands.size():
		var h := men.hands[n]; var i := maxi(h.man, 0); _hdata[n * 8] = _data[i * 4] + 0.5; _hdata[n * 8 + 1] = _data[i * 4 + 1] if h.bearer else 0.0; _hdata[n * 8 + 3] = 4.0; _hdata[n * 8 + 7] = 3.0
		if h.man >= 0: _data[i * 4 + 3] = 1.0 if h.bearer else 0.0; _data[i * 4 + 2] = 0.0
	_tex.update(_img(_data)); _htex.update(_img(_hdata))
