class_name Art
## The sculpted figures of art/ (made by art/*.py): triangles from <name>.json, colours and surface direction from <name>_c.png and <name>_n.png.
const BUGS := ["hive", "ember"]
const GANTS := ["a", "b", "c"]      # termagants: A short gun with a sac on top, B long thin gun, C three mouths
const MEN := ["krieg", "cadian"]
const STEPS := ["near", "middle", "far"]
const RIG := {"rig": [Vector2(), Vector2(), Vector2(), Vector2(), Vector2(-0.19, 0.93), Vector2(0.11, 0.51), Vector2(-0.275, 0.405), Vector2(-0.02, 0.0)], "reach": 0.55, "shoulder": Vector2(0.33, 1.12), "neck": Vector2(0.60, 1.20), "lift": 0.95}      # side view (forward, up), as in art/gaunt.py
static var _made := {}

static func mesh(n: String) -> ArrayMesh:
	if _made.has(n): return _made[n]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/out/%s.json" % n)); var c: int = d.pos.size() / 3; var p := PackedVector3Array(); var nn := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array()
	for i in c:
		p.append(Vector3(d.pos[i * 3], d.pos[i * 3 + 1], d.pos[i * 3 + 2])); nn.append(Vector3(d.nor[i * 3], d.nor[i * 3 + 1], d.nor[i * 3 + 2])); u.append(Vector2(d.uv[i * 2], d.uv[i * 2 + 1]))
		u2.append(Vector2(d.part[i * 3], d.part[i * 3 + 1] + (4.0 if d.part[i * 3 + 2] < 0 else 0.0)))      # +4: the mirrored side
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in c: s.set_normal(nn[i]); s.set_uv(u[i]); s.set_uv2(u2[i]); s.add_vertex(p[i])
	s.index(); var m := s.commit(); m.set_meta("tris", c / 3); _made[n] = m; return m

static func tris(n: String) -> int: return mesh(n).get_meta("tris")

static func _tex(n: String) -> Texture2D:
	var i := Image.load_from_file(ProjectSettings.globalize_path("res://art/out/%s.png" % n)); i.generate_mipmaps(); return ImageTexture.create_from_image(i)

static var _skins := {}

static func dress(n: String, m: ShaderMaterial, bug: bool) -> void:
	m.shader = load("res://shaders/%s.gdshader" % ("gaunt" if bug else "trooper")); 
	if not _skins.has(n): _skins[n] = [_tex(n + "_c"), _tex(n + "_n")]
	m.set_shader_parameter("skin", _skins[n][0]); m.set_shader_parameter("dirs", _skins[n][1])
	if bug: m.set_shader_parameter("rig", PackedVector2Array(RIG.rig)); for k in ["reach", "shoulder", "neck", "lift"]: m.set_shader_parameter(k, RIG[k])

## Trench pieces, guns and stores (art/works.py).
static var _props := {}
static func prop(n: String, mud := 0.0) -> ShaderMaterial:
	if _props.has(n): return _props[n]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop.gdshader"); m.set_shader_parameter("mud", mud)
	if not _skins.has(n): _skins[n] = [_tex(n + "_c"), _tex(n + "_n")]
	m.set_shader_parameter("skin", _skins[n][0]); m.set_shader_parameter("dirs", _skins[n][1]); _props[n] = m; return m
