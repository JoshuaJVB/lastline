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

func setup(battle: Battle) -> void:
	b = battle; _was = b.men.pos.duplicate(); _data.resize(M * 4); _hdata.resize(maxi(b.men.hands.size() * 2, 1) * 4)
	for i in M: _data[i * 4] = fposmod(i * 0.618, 1.0)
	_tex = ImageTexture.create_from_image(_img(_data)); _htex = ImageTexture.create_from_image(_img(_hdata)); _t = b.clock
	_wear(b._men, _tex); _wear(b._bear, _htex)

func _img(d: PackedFloat32Array) -> Image: return Image.create_from_data(d.size() / 4, 1, false, Image.FORMAT_RGBAF, d.to_byte_array())

func _wear(mm: MultiMesh, tex: Texture2D) -> void:
	for c in b.get_children():
		if c is MultiMeshInstance3D and c.multimesh == mm: var m: ShaderMaterial = c.material_override; m.set_shader_parameter("feet", tex); m.set_shader_parameter("has_feet", true)

func _process(_d: float) -> void:            # a child of the battle: runs after its step
	var dt := b.clock - _t; if dt <= 0.0: return
	_t = b.clock; var men := b.men; var k := 1.0 - exp(-10.0 * dt); var pos := men.pos; var st := men.state
	for i in M:
		if st[i] == Garrison.NONE: continue
		var j := i * 4; var v := _data[j + 1]
		if st[i] != Garrison.GO and v == 0.0: _was[i] = pos[i]; continue
		var e := pos[i] - _was[i]; _was[i] = pos[i]; var gone := sqrt(e.x * e.x + e.z * e.z)
		if gone > 3.0: gone = 0.0              # put somewhere else, not walked
		v += (gone / dt - v) * k; if v < 0.05: v = 0.0
		_data[j + 1] = v; _data[j] = fposmod(_data[j] + gone / (1.0 + 0.32 * v), 1.0)      # the shader works out the same step length
	for n in men.hands.size():
		var h := men.hands[n]; var i := maxi(h.man, 0); _hdata[n * 8] = _data[i * 4] + 0.5; _hdata[n * 8 + 1] = _data[i * 4 + 1] if h.bearer else 0.0
	_tex.update(_img(_data)); _htex.update(_img(_hdata))
