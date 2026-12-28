class_name Strip extends Control
## The state of the front at a glance: 12 sectors, four lines, and the strongpoints behind them. Enemy at the top.
## The trench or strongpoint under the mouse is framed here and lit up on the ground; on the ground itself only while Alt is held. Click a box and the camera goes there.
var b: Battle
var cam: FlyCam
var on := NOTHING                # what the mouse is on: sector, line, strongpoint (or -1)
var here := false                # the mouse is on the grid itself
var mouse := Vector2(-1000, -1000)
var _mark: MeshInstance3D
var _of := NOTHING               # what is lit up on the ground
const NOTHING := Vector3i(-1, -1, -1)
const CLOSE := 130.0             # m the camera goes to
const NEAR := 22.0               # m from a trench the mouse still counts as on it
const WIDE := 4.5                # m to either side that light up
func _init(battle: Battle) -> void: b = battle; custom_minimum_size = Vector2(336, 104); mouse_filter = MOUSE_FILTER_PASS
func _process(_d: float) -> void:
	queue_redraw(); here = _has_point(mouse - global_position)
	if here: on = _box_at(mouse - global_position)
	elif not Input.is_key_pressed(KEY_ALT): on = NOTHING      # or trenches light up all the time while the camera is moved
	elif cam and mouse.x >= 0.0 and Engine.get_process_frames() % 3 == 0: on = _trench_at(cam.ground_at(mouse))
	_light()
func _input(e: InputEvent) -> void: if e is InputEventMouse: mouse = e.position
func _has_point(p: Vector2) -> bool: return Rect2(0, -16, b.men.SECS * 28, 114).has_point(p)
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	accept_event(); var t := _box_at(e.position); if t == NOTHING: return
	var p := _place(t) if t.z < 0 else b.plan.forts[t.z].c
	p.x = clampf(p.x, -390.0, 390.0); cam.set_tactical(true); cam.turn = 0.0; cam.dist = CLOSE; cam.focus = Vector3(p.x, b.land.ground(p.x, p.y), p.y - 10.0)

func _place(t: Vector3i) -> Vector2: var x := b.men.mid(t.x); return Vector2(x, b.plan.z_at(t.y, x))
## Which box is there. On a sector's number: the trench its men hold now.
func _box_at(p: Vector2) -> Vector3i:
	var k := clampi(int(p.x / 28.0), 0, b.men.SECS - 1); var l := clampi(int(p.y / 20.0), 0, Garrison.LAST); if p.y < 0.0: l = mini(b.men.held[k], Garrison.LAST)
	if p.y >= 0.0: for n in b.plan.forts.size(): if b.plan.forts[n].line != Garrison.LAST and _box(Vector3i(k, b.plan.forts[n].line, n)).has_point(p): return Vector3i(k, b.plan.forts[n].line, n)
	return Vector3i(k, l, b.men.fort_of(k) if l == Garrison.LAST else -1)
## Which trench or strongpoint is there on the ground.
func _trench_at(p: Vector3) -> Vector3i:
	if absf(p.x) > b.plan.HALF + 5.0: return NOTHING
	var q := Vector2(p.x, p.z); var k := b.men.sec_of(p.x); var best := NEAR; var l := -1
	for n in b.plan.forts.size(): if b.plan.forts[n].c.distance_to(q) < Defence.RING + 4.0: return Vector3i(k, b.plan.forts[n].line, n)
	for i in Defence.LINES: var d := absf(b.plan.near_line(q, i)); if d < best: best = d; l = i
	return Vector3i(k, l, -1) if l >= 0 else NOTHING
func _wide() -> int: return b.men.SECS / b.plan.FORTS[-1][1] * 28      # of a strongpoint on the last line: over all its sectors
func _box(t: Vector3i) -> Rect2:
	if t.y == Garrison.LAST: return Rect2(b.men.fort_of(t.x) / 2 * _wide(), 80, _wide() - 2, 17)
	return Rect2(t.z / 2 * _wide() + _wide() - 13, 39, 24, 19) if t.z >= 0 else Rect2(t.x * 28, t.y * 20, 26, 17)

## That trench on the ground, as far as the sector goes, or the ring of the strongpoint.
func _light() -> void:
	if _mark == null:
		_mark = MeshInstance3D.new(); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.no_depth_test = true; _mark.material_override = m; b.add_child(_mark)
	_mark.visible = on != NOTHING; if on == NOTHING or on == _of: return
	_of = on; var way := PackedVector2Array(); var ways: Array[PackedVector2Array] = []
	if on.z >= 0: for a in 41: way.append(b.plan.forts[on.z].c + Vector2.from_angle(a * TAU / 40.0) * Defence.RING)
	else: ways = _ways()
	if way.size(): ways.append(way)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w in ways: _ribbon(st, w)
	_mark.mesh = st.commit()
## The trench the mouse is on, as one or more runs of points.
func _ways() -> Array[PackedVector2Array]:
	var way := PackedVector2Array(); for x in range(int(b.men.mid(on.x) - b.plan.HALF / b.men.SECS) + 1, int(b.men.mid(on.x) + b.plan.HALF / b.men.SECS), 2): way.append(Vector2(x, b.plan.z_at(on.y, x)))
	return [way]
func _ribbon(st: SurfaceTool, way: PackedVector2Array) -> void:
	var last := []
	for i in way.size():
		var side := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized().orthogonal() * WIDE; var row := []
		for s: float in [-1.0, -0.86, 0.86, 1.0]: var p := way[i] + side * s; row.append(Vector3(p.x, b.land.ground(p.x, p.y) + 0.4, p.y))
		if last.size(): for s in 3: st.set_color(Color(1.0, 0.92, 0.5, 0.10 if s == 1 else 0.85)); for v: Vector3 in [last[s], last[s + 1], row[s + 1], last[s], row[s + 1], row[s]]: st.add_vertex(v)
		last = row
func _draw() -> void:
	for k in b.men.SECS: draw_string(ThemeDB.fallback_font, Vector2(k * 28, -4), str(k + 1), HORIZONTAL_ALIGNMENT_CENTER, 26, 14 if k == on.x else 11, Color(1.0, 0.93, 0.55) if k == on.x else Color(1, 1, 1, 0.65))
	for k in b.men.SECS:
		var h := b.men.held[k]
		for l in Defence.LINES - 1:
			var r := Rect2(k * 28, l * 20, 26, 17); var c := Color(0.55, 0.12, 0.10, 0.85) if l < h else Color(0.42, 0.50, 0.33, 0.9)
			if l >= h: c = c.lerp(Color(0.92, 0.48, 0.08, 0.95), clampf((0.75 - b.men.nerve_at(l * b.men.SECS + k)) / 0.65, 0.0, 1.0))      # the more frightened, the more orange
			if l == h - 1 and b.men.push[l * b.men.SECS + k] >= 0.0 and fposmod(b.clock * 2.0, 1.0) < 0.5: c = Color(0.95, 0.80, 0.35)
			draw_rect(r, c); var n: int = b.men.by[l][k].reduce(func(a, o): return a + int(b.men.posts[o].man >= 0), 0)
			if l >= h or n > 0: draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(n), HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color(1, 1, 1, 0.9))
			if l >= h: _bar(r, b.men.supply(l * b.men.SECS + k))
	for n in b.plan.forts.size():      # on the last line a bar over its three sectors, on the third a box where it stands
		var back := b.plan.forts[n].line == Garrison.LAST; var men := b.men.inside(n).size(); var gone := b.men.gone[n] == 1 or (back and range(b.men.SECS).any(func(k): return b.men.fort_of(k) == n and b.men.held[k] > Garrison.LAST))
		var r := Rect2(n / 2 * _wide(), 80, _wide() - 2, 17) if back else Rect2(n / 2 * _wide() + _wide() - 13, 39, 24, 19); draw_rect(r, Color(0.55, 0.12, 0.10, 0.95) if gone else Color(0.42, 0.50, 0.33, 0.95)); if not back: draw_rect(r, Color(0.95, 0.80, 0.35) if b.men.cut[n] else Color(0.1, 0.1, 0.1), false, 2.0)
		draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(men), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, 0.9)); if not gone: _bar(r, b.men.supply(n, true))
	if on != NOTHING: draw_rect(_box(on).grow(1.5), Color(1.0, 0.95, 0.5), false, 3.0)
## How much the machine guns there still have: a thin line along the bottom, red when it runs short.
func _bar(r: Rect2, v: float) -> void:
	if v >= 0.0: draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 3), Color(0.1, 0.1, 0.1, 0.8)); draw_rect(Rect2(r.position.x + 1, r.end.y - 3, (r.size.x - 2) * v, 3), Color(0.95, 0.85, 0.45) if v > 0.25 else Color(1.0, 0.25, 0.15))
