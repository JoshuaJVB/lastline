class_name ScarpLand extends Land
## The cliff wall: low open ground, a wall of rock across it from edge to edge, and three ways up - an old slide (the breach), the tip of a long headland (the spur),
## and a dry canyon. Made by tools/scarp.py and only read here.

const SPUR := Vector2(-183, -300)
const BREACH := Vector2(7, -130)
const CANYON := Vector2(300, -140)
## The swarm comes up all three openings at once, each part by the one nearest to it. By walking distance alone nearly all of it would take the breach, so a metre through
## these two costs it more: with that, and the men there who draw it (LURE), the dividing lines on the open ground lie about half way between the openings. Ours: 210 m in all.
const DEARER: Array[Rect2i] = [Rect2i(-153, -120, 295, 60), Rect2i(-233, -330, 95, 75)]
const INNER := Vector2(227, 215)       # where the canyon lets go of whoever came through it
var sky := PackedByteArray()
var stones := PackedByteArray()
var left := PackedByteArray()
var dug := PackedByteArray()          # how much the ground was dug up there
var rocks := PackedFloat32Array()     # x, z, m across, one after the other

func make(_s: int) -> void:
	var f := FileAccess.open("res://scarp/scarp.bin", FileAccess.READ); var c := W * DEEP; var raw := f.get_buffer(c * 2); height.resize(c)
	for k in c: height[k] = raw.decode_s16(k * 2) / 400.0
	sky = f.get_buffer(c); stones = f.get_buffer(c); left = f.get_buffer(c); rocks = f.get_buffer(f.get_32() * 12).to_float32_array()
	var tr := f.get_buffer(f.get_32() * 8).to_float32_array(); for k in tr.size() / 2: trees.append(Vector3(tr[k * 2], 0, tr[k * 2 + 1]))
	flags.resize(GW * ROWS); wood.resize(GW * ROWS); for t in trees: var w := cell_of(Vector2(t.x, t.z)); wood[w.y * GW + w.x] = 1
	mask.resize(c); bed_kind.resize(c); dug.resize(c)

## Once nobody moves the rocks any more: a big one is something to go round.
func settle() -> void:
	for k in rocks.size() / 3:
		var s := rocks[k * 3 + 2]; if s < 1.6: continue
		var p := cell_of(Vector2(rocks[k * 3], rocks[k * 3 + 1])); flags[p.y * GW + p.x] = int(s)
	for r in DEARER: for z in range(r.position.y, r.end.y, 2): for x in range(r.position.x, r.end.x, 2): var p := cell_of(Vector2(x, z)); flags[p.y * GW + p.x] |= 1024

## What the Guard dug, for the ground's picture; and no loose rock in a trench.
func dug_by(p: Defence) -> void:
	for k in mask.size(): dug[k] = 255 if mask[k] < -0.6 else int(150.0 * clampf(absf(mask[k]), 0.0, 1.0))
	var r := PackedFloat32Array()
	for k in rocks.size() / 3: var q := Vector2(rocks[k * 3], rocks[k * 3 + 1]); if p._in_trench(q, 3.0 + rocks[k * 3 + 2]) == 0.0: r.append_array([q.x, q.y, rocks[k * 3 + 2]])
	rocks = r
func show_trees() -> void: show_things()

func show_ground() -> void:
	mats.ground = Shapes.mat("res://scarp/scarp.gdshader"); var c := W * DEEP; var px := PackedByteArray(); px.resize(c * 4)
	for k in c: px[k * 4] = sky[k]; px[k * 4 + 1] = stones[k]; px[k * 4 + 2] = left[k]; px[k * 4 + 3] = dug[k]
	mats.ground.set_shader_parameter("hm", ImageTexture.create_from_image(Image.create_from_data(W, DEEP, false, Image.FORMAT_RF, height.to_byte_array())))
	mats.ground.set_shader_parameter("marks", ImageTexture.create_from_image(Image.create_from_data(W, DEEP, false, Image.FORMAT_RGBA8, px)))
	mats.ground.set_shader_parameter("skin", _array("c")); mats.ground.set_shader_parameter("dirs", _array("n"))
	_ground_mesh(); for m in get_children(): if m is MeshInstance3D and (m as MeshInstance3D).mesh.size.x < 1000.0: (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _array(what: String) -> Texture2DArray:
	var l: Array[Image] = []; for k: String in ["mud", "bed", "dug"]: var i := Image.load_from_file(ProjectSettings.globalize_path("res://art/out/ground_%s_%s.png" % [k, what])); i.generate_mipmaps(); l.append(i)
	var t := Texture2DArray.new(); t.create_from_images(l); return t

## Fallen rocks: a ball with flat pieces broken off it. Four shapes, each in all sizes.
func _rock(r: RandomNumberGenerator) -> ArrayMesh:
	var cut: Array[Vector4] = []
	for k in 13: var v := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized(); cut.append(Vector4(v.x, v.y, v.z, r.randf_range(0.30, 0.52)))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const A := 12; const B := 7; var pts: Array[Vector3] = []
	for j in B + 1: for i in A:
		var d := Vector3(sin(PI * j / B) * cos(TAU * i / A), cos(PI * j / B), sin(PI * j / B) * sin(TAU * i / A)); var far := 0.56
		for q in cut: var o := d.x * q.x + d.y * q.y + d.z * q.z; if o > 0.05: far = minf(far, q.w / o)
		pts.append(d * far * Vector3(1.0, 0.62, 0.8))
	for j in B: for i in A:
		var a := pts[j * A + i]; var b := pts[j * A + (i + 1) % A]; var c := pts[(j + 1) * A + i]; var e := pts[(j + 1) * A + (i + 1) % A]
		if j > 0: _face(st, a, b, e)
		if j < B - 1: _face(st, a, e, c)
	return st.commit()
func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a); if n.length() < 0.000001: return
	st.set_normal(-n.normalized()); for v: Vector3 in [a, c, b]: st.set_color(Color(0.235, 0.19, 0.147)); st.add_vertex(v)

const CELL := 75.0
func show_things() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5; var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.95; m.metallic_specular = 0.12
	var shapes: Array[Mesh] = []; for k in 4: shapes.append(_rock(r))
	var by := {}
	for k in rocks.size() / 3:
		var p := Vector3(rocks[k * 3], 0, rocks[k * 3 + 1]); var s := rocks[k * 3 + 2]; p.y = ground(p.x, p.z) + s * r.randf_range(-0.16, 0.10); var tint := r.randf_range(0.65, 1.2)
		by.get_or_add([k % 4, s > 1.3, floori(p.x / CELL), floori(p.z / CELL)], []).append([Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf() * TAU, r.randf_range(-0.5, 0.5))).scaled(Vector3.ONE * s), p), Color(tint, tint * r.randf_range(0.95, 1.0), tint * r.randf_range(0.88, 1.0))])
	for c: Array in by: _batch(by[c], shapes[c[0]], m, c[1], 0.0, 0.0 if c[1] else 260.0)
	var wood_ := {}
	for i in trees.size():
		var p := trees[i]; p.y = ground(p.x, p.z) - 0.15; var pick := r.randf(); var kind := "tree_snapped" if pick < 0.28 else ("tree_bare" if pick < 0.62 else "tree_worn")
		wood_.get_or_add([kind, floori(p.x / CELL), floori(p.z / CELL)], []).append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.1)), p), Color.WHITE])
	for c: Array in wood_: _batch(wood_[c], Art.mesh(c[0]), Scenery.mat(), true, 0.0, 130.0); _batch(wood_[c], Art.mesh(c[0] + "_far"), Scenery.mat(), true, 130.0, 0.0)
func _batch(l: Array, mesh: Mesh, m: Material, shadow: bool, from: float, to: float) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = l.size(); var mid: Vector3 = l[0][0].origin
	for i in l.size(): mm.set_instance_transform(i, Transform3D(l[i][0].basis, l[i][0].origin - mid)); mm.set_instance_color(i, l[i][1])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.position = mid; mi.visibility_range_begin = from; mi.visibility_range_end = to
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
