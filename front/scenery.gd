class_name Scenery extends Works
## Ground and woods (art/ground.py, art/trees.py), drawn where Land has them: the same trees in the same places, as tall as before. Looks only.
const KINDS := ["mud", "bed", "dug", "leaf"]
static var _mat := {}
var _old: Array[Node3D] = []

func dress(battle: Battle, ground: bool, woods: bool) -> void:
	b = battle; land = b.land
	if ground: _ground()
	if woods: _woods()

## For measuring: the ground and trees as they were, and back.
func turn(new: bool) -> void:
	visible = new; for c in _old: c.visible = not new
	land.mats.ground.shader = load("res://shaders/earth.gdshader" if new else "res://shaders/land.gdshader")

func _array(what: String) -> Texture2DArray:
	var l: Array[Image] = []; for k: String in KINDS: var i := Image.load_from_file(ProjectSettings.globalize_path("res://art/out/ground_%s_%s.png" % [k, what])); i.generate_mipmaps(); l.append(i)
	var t := Texture2DArray.new(); t.create_from_images(l); return t

func _ground() -> void:
	var dug := PackedFloat32Array(); dug.resize(land.mask.size()); for k in dug.size(): dug[k] = maxf(-land.mask[k], 0.0)
	var i := Image.create_from_data(Field.W, Land.DEEP, false, Image.FORMAT_RF, dug.to_byte_array()); for n in 3: i.shrink_x2()
	var m: ShaderMaterial = land.mats.ground; m.shader = load("res://shaders/earth.gdshader"); m.set_shader_parameter("halo", ImageTexture.create_from_image(i)); m.set_shader_parameter("skin", _array("c")); m.set_shader_parameter("dirs", _array("n"))

static func mat() -> ShaderMaterial:
	if _mat.is_empty(): var m := ShaderMaterial.new(); m.shader = load("res://shaders/tree.gdshader"); m.set_shader_parameter("skin", Art._tex("tree_c")); _mat["m"] = m
	return _mat["m"]

func _woods() -> void:
	var by := {}; var n := land.trees.size(); var none := n
	for i in n:
		var p := land.trees[i]; p.y = land.ground(p.x, p.z) - 0.15; var f := fposmod(i * 0.618, 1.0); var pick := fposmod(i * 0.7549, 1.0); var ahead := smoothstep(60.0, -40.0, p.z - b.plan.z_at(0, clampf(p.x, -430, 430)))      # 1 on the enemy's side
		var t := Transform3D(Basis(Vector3.UP, f * TAU).scaled(Vector3.ONE * lerpf(0.75, 1.3, fposmod(i * 0.377, 1.0))), p); var dead := lerpf(0.10, 0.48, ahead)
		by.get_or_add("tree_snapped" if pick < dead * 0.45 else ("tree_bare" if pick < dead else ("tree_worn" if pick < dead + (1.0 - dead) * lerpf(0.35, 0.8, ahead) else "tree_fir")), []).append(t)
		if i % 24 == 7: by.get_or_add("tree_log", []).append(_lying(p + Vector3(2.4, 0, 1.1), f * TAU))
	var scrub := []; var r := RandomNumberGenerator.new(); r.seed = 77 + land.seed_
	for c in land.wood.size():
		if land.wood[c] == 0 or r.randf() > 0.34: continue
		var x := (c % Field.GW) * 2.0 - 449.0 + r.randf_range(-0.9, 0.9); var z := (c / Field.GW) * 2.0 - 499.0 + r.randf_range(-0.9, 0.9); if absf(land.ground(x + 1, z) - land.ground(x - 1, z)) > 1.6 or _dug(x, z): continue
		scrub.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.35)), Vector3(x, land.ground(x, z), z)))
	for k: String in by: _spread(by[k], Art.mesh(k), mat(), 0.0, WOOD, true); _spread(by[k], Art.mesh(k + "_far"), mat(), WOOD, 0.0, true)
	_spread(scrub, Art.mesh("tree_scrub"), mat(), 0.0, NEAR, false)
	for c in land.get_children(): if c is MultiMeshInstance3D and c.multimesh.instance_count == none: c.visible = false; _old.append(c)
const WOOD := 95.0

func _dug(x: float, z: float) -> bool: return land.mask[int(z + 500.0) * Field.W + int(x + 450.0)] < -0.15 or absf(land.mask[int(z + 500.0) * Field.W + int(x + 450.0)]) > 0.5
func _lying(p: Vector3, yaw: float) -> Transform3D:
	var d := Vector3(cos(yaw), 0, -sin(yaw)); var u := land.ground(p.x + d.x * 2.5, p.z + d.z * 2.5); var v := land.ground(p.x - d.x * 2.5, p.z - d.z * 2.5); var x := Vector3(d.x * 5.0, u - v, d.z * 5.0).normalized(); var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), Vector3(p.x, maxf((u + v) * 0.5, land.ground(p.x, p.z)) - 0.05, p.z))
