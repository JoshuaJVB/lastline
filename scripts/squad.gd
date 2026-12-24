class_name Squad extends Node3D
## Four marines: select, move, fire on their own. Bolts and body contact are resolved in shaders/tide.glsl.
## All numbers are ours: first guesses.

const N := 4
const SPEED := 5.5              # m/s
const RADIUS := 0.9            # m
const FIRE_RATE := 7.0          # bolts per second
const RANGE := 55.0             # m
const SPREAD := 0.010           # radians
const BOLT_SPEED := 320.0       # m/s
const TURN := 9.0               # rad/s
const CROWD := 0.45             # how much each body in the way slows a marine
const HEALTH := 100.0
const REST := 3.0               # s without a blow before he starts to recover
const RECOVER := 6.0            # health per second
const NOTICE := Vector2(8, 70)  # m: how far off xenos turn on him, quiet .. loud
const LOUDER := 35.0            # s of standing and firing to go from quiet to loud
const QUIETER := 12.0           # s to fade again
const SPACING := 2.5            # m between marines in line: close enough to stand as one wall (LOCK in tide.glsl)
const START := Vector2(-75, 136)

class Marine:
	var id := 0
	var pos := Vector3.ZERO
	var vel := Vector2.ZERO
	var yaw := 0.0              # 0 = facing north, toward the enemy
	var path := PackedVector2Array()
	var stuck := 0.0
	var cool := 0.0
	var fired := 0
	var step := 0.0
	var selected := false
	var health := HEALTH
	var harmed := 0.0           # damage total already taken off his health
	var calm := 99.0            # s since the last blow
	var noise := 0.0            # 0 quiet .. 1 loud
	var down := false
	var fall := 0.0
	var flash := 0.0
	var body: Node3D
	var legs: Array[MeshInstance3D] = []
	var ring: MeshInstance3D
	var muzzle: MeshInstance3D
	var light: OmniLight3D

var field: Field
var tide: Tide
var war: War
var men: Array[Marine] = []
var hits := 0
var misses := 0
signal fell(who: int)
var active := true              # false while flying free: the mouse then belongs to the camera
var _rng := RandomNumberGenerator.new()
var _shot_id := 0
var _by_shot := {}              # shot id -> marine
var _bolts: Array = []          # start, end, launch time, flight time, agent, kind
var _mm: MultiMesh
var _drag := Vector2.INF
var _order := Vector3.INF       # where the right button went down
var _box: Panel
var _marks: Array = []
var _rings: Array[StandardMaterial3D] = []

func setup(f: Field, t: Tide, w: War, ui: CanvasLayer) -> void:
	field = f; tide = t; war = w; _rng.seed = 11; tide.on_hit = _on_hit
	for on in 3:
		var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.no_depth_test = true
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.albedo_color = [Color(0.35, 0.6, 1.0, 0.5), Color(0.35, 1.0, 0.45, 0.95), Color(1.0, 0.15, 0.1, 1.0)][on]
		rm.disable_fog = true; _rings.append(rm)
	var vc := StandardMaterial3D.new(); vc.vertex_color_use_as_albedo = true; vc.vertex_color_is_srgb = true; vc.roughness = 0.5; vc.metallic = 0.2
	var hot := StandardMaterial3D.new(); hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hot.albedo_color = Color(6.0, 3.6, 1.2)
	for i in N:
		var m := Marine.new(); m.id = i
		var p := START + Vector2((i - 1.5) * SPACING, 0); m.pos = Vector3(p.x, field.ground(p.x, p.y), p.y)
		m.body = Node3D.new(); add_child(m.body)
		var torso := MeshInstance3D.new(); torso.mesh = Shapes.marine_body(); torso.material_override = vc; m.body.add_child(torso)
		for sg: float in [-1.0, 1.0]:
			var l := MeshInstance3D.new(); l.mesh = Shapes.marine_leg(); l.material_override = vc; l.position = Vector3(0.27 * sg, 1.05, 0); m.body.add_child(l); m.legs.append(l)
		m.muzzle = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.2; sp.height = 0.6; sp.radial_segments = 6; sp.rings = 3
		m.muzzle.mesh = sp; m.muzzle.material_override = hot; m.muzzle.position = Vector3(0.38, 1.6, -1.45); m.muzzle.rotation.x = PI / 2; m.body.add_child(m.muzzle)
		m.light = OmniLight3D.new(); m.light.light_color = Color(1, 0.7, 0.35); m.light.omni_range = 9; m.light.position = Vector3(0.38, 1.9, -1.8); m.body.add_child(m.light)
		m.ring = MeshInstance3D.new(); var to := TorusMesh.new(); to.inner_radius = 1.12; to.outer_radius = 1.3; to.rings = 32; to.ring_segments = 4; m.ring.mesh = to; add_child(m.ring)
		men.append(m)
	select([0, 1, 2, 3])
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; var bm := BoxMesh.new(); bm.size = Vector3(0.09, 0.09, 1.0); bm.material = hot
	_mm.mesh = bm; _mm.instance_count = 96; _mm.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	_box = Panel.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.3, 1, 0.4, 0.12); sb.border_color = Color(0.4, 1, 0.5, 0.9); sb.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", sb); _box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.hide(); ui.add_child(_box)
	var bars := SquadBars.new(); bars.squad = self; bars.set_anchors_preset(Control.PRESET_FULL_RECT); bars.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(bars)
	_upload(); draw(0.0)

func centre() -> Vector3:
	var c := Vector3.ZERO
	var a := standing()
	if a.is_empty(): a = men
	for m in a: c += m.pos
	return c / a.size()

func standing() -> Array[Marine]:
	return men.filter(func(m: Marine) -> bool: return not m.down)

func attention() -> float:
	var n := 0.0
	for m in standing(): n = maxf(n, m.noise)
	return n

func selected() -> Array[Marine]:
	return men.filter(func(m: Marine) -> bool: return m.selected)

func select(ids: Array, add := false) -> void:
	for m in men:
		m.selected = not m.down and (ids.has(m.id) or (add and m.selected))
		m.ring.material_override = _rings[1 if m.selected else 0]

# --- orders -------------------------------------------------------------------------------------

## `line` sets which way the squad's line runs; without it, across the direction of travel.
func order_move(to: Vector2, line := Vector2.ZERO) -> void:
	var sel := selected()
	if sel.is_empty(): return
	var c := Vector2.ZERO
	for m in sel: c += Vector2(m.pos.x, m.pos.z) / sel.size()
	var side := (to - c).normalized().orthogonal() if to.distance_to(c) > 0.5 else Vector2.RIGHT
	if line != Vector2.ZERO: side = line.normalized()
	# A line across the direction of travel; each man keeps his place in it, so paths don't cross.
	sel.sort_custom(func(a: Marine, b: Marine) -> bool: return Vector2(a.pos.x, a.pos.z).dot(side) < Vector2(b.pos.x, b.pos.z).dot(side))
	for i in sel.size():
		var m: Marine = sel[i]
		var spot := field.open_spot((to + side * (i - (sel.size() - 1) * 0.5) * SPACING).clamp(Vector2(-388, -470), Vector2(388, 212)))
		m.path = field.route(Vector2(m.pos.x, m.pos.z), spot); m.stuck = 0.0
		_mark(spot)

func _mark(p: Vector2) -> void:
	var r := MeshInstance3D.new(); var to := TorusMesh.new(); to.inner_radius = 0.7; to.outer_radius = 0.95; to.ring_segments = 4; r.mesh = to
	r.material_override = _rings[1]; r.position = Vector3(p.x, field.ground(p.x, p.y) + 0.2, p.y); add_child(r); _marks.append([r, 0.8])

func ground_at(screen: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d(); var o := cam.project_ray_origin(screen); var d := cam.project_ray_normal(screen); var t := 0.0
	while t < 900.0:
		var p := o + d * t; var h := p.y - field.ground(p.x, p.z)
		if h < 0.05: return p
		t += maxf(h * 0.5, 0.1)
	return Vector3.INF

func _pick(screen: Vector2) -> int:
	var cam := get_viewport().get_camera_3d(); var best := -1; var bd := 45.0
	for m in standing():
		var d := cam.unproject_position(m.pos + Vector3(0, 1.2, 0)).distance_to(screen)
		if d < bd: bd = d; best = m.id
	return best

func _unhandled_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _drag = e.position
		elif _drag != Vector2.INF:
			var r := Rect2(_drag, Vector2.ZERO).expand(e.position); var ids: Array = []
			if r.size.length() < 8.0:
				var id := _pick(e.position)
				if id >= 0: ids = [id]
			else:
				var cam := get_viewport().get_camera_3d()
				for m in men:
					var p := m.pos + Vector3(0, 1.2, 0)
					if not cam.is_position_behind(p) and r.has_point(cam.unproject_position(p)): ids.append(m.id)
			select(ids, e.shift_pressed); _drag = Vector2.INF; _box.hide()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		var g := ground_at(e.position)
		if e.pressed: _order = g
		elif _order != Vector3.INF:
			var a := Vector2(_order.x, _order.z); var b := Vector2(g.x, g.z) if g != Vector3.INF else a
			if a.distance_to(b) > 2.5: order_move((a + b) * 0.5, b - a)    # dragged: stand along the drag
			else: order_move(a)
			_order = Vector3.INF
	elif e is InputEventMouseMotion and _drag != Vector2.INF:
		var r := Rect2(_drag, Vector2.ZERO).expand(e.position)
		_box.visible = r.size.length() >= 8.0; _box.position = r.position; _box.size = r.size
	elif e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_1 and k <= KEY_4: select([k - KEY_1], e.shift_pressed)
		elif k == KEY_5: select([0, 1, 2, 3])

# --- simulation ---------------------------------------------------------------------------------

func step(dt: float) -> void:
	for m in men: _suffer(m, dt)
	for m in standing(): _move(m, dt)
	for i in N:
		for j in range(i + 1, N):       # brothers don't share a spot
			if men[i].down or men[j].down: continue
			var d := men[j].pos - men[i].pos; d.y = 0; var l := d.length()
			if l < RADIUS * 2.0:
				var p := (d / l if l > 0.01 else Vector3.RIGHT) * (RADIUS * 2.0 - l) * 0.5
				_shift(men[i], Vector2(-p.x, -p.z)); _shift(men[j], Vector2(p.x, p.z))
	for m in standing(): _fight(m, dt)
	var land := {}
	for k in range(_bolts.size() - 1, -1, -1):
		var b: Array = _bolts[k]
		if war.clock < b[2] + b[3]: continue
		if b[5] == 1:
			var d: Vector3 = b[1] - b[0]; var f := Vector2(d.x, d.z).normalized()
			land[b[4]] = Vector4(b[4], f.x, f.y, land[b[4]].w + 1.0 if land.has(b[4]) else 1.0)
			war._blast_fx(b[1] - Vector3(0, 0.5, 0), 0.8, 0.45)
		_bolts.remove_at(k)
	for v: Vector4 in land.values(): tide.impacts.append(v)
	_upload()

func _suffer(m: Marine, dt: float) -> void:
	if m.down: m.fall = minf(m.fall + dt * 2.2, 1.0); return
	var blow := tide.harm[m.id] - m.harmed; m.harmed += blow; m.calm += dt
	if blow > 0.0: m.health -= blow; m.calm = 0.0
	elif m.calm > REST: m.health = minf(m.health + RECOVER * dt, HEALTH)
	# Standing and firing draws the tide; on the move he draws far less; silence lets it forget him.
	var fighting := tide.tpos[m.id].w > 0.5 or m.calm < 1.0
	var want := (0.3 if m.vel.length() > 2.0 else 1.0) if fighting else 0.0
	m.noise = move_toward(m.noise, want, dt / (LOUDER if want > m.noise else QUIETER))
	if m.health <= 0.0:
		m.health = 0.0; m.down = true; m.path.clear(); m.vel = Vector2.ZERO; m.flash = 0.0; m.noise = 0.0
		m.selected = false; m.ring.hide(); fell.emit(m.id)

func _shift(m: Marine, by: Vector2) -> void:
	var p := Vector2(m.pos.x, m.pos.z)
	if not field.blocked(p + by): p += by
	elif not field.blocked(p + Vector2(by.x, 0)): p.x += by.x
	elif not field.blocked(p + Vector2(0, by.y)): p.y += by.y
	m.pos = Vector3(p.x, field.ground(p.x, p.y), p.y)

func _move(m: Marine, dt: float) -> void:
	var p := Vector2(m.pos.x, m.pos.z); var want := Vector2.ZERO
	while m.path.size() > 1 and (p.distance_to(m.path[0]) < 1.0 or field.walkable_line(p, m.path[1])): m.path.remove_at(0)
	if not m.path.is_empty():
		var to := m.path[0] - p; var l := to.length()
		if m.path.size() == 1 and l < 0.25: m.path.clear()
		else:
			want = to / l * SPEED * (clampf(l / 1.2, 0.3, 1.0) if m.path.size() == 1 else 1.0)
			# Bodies in the way: contact points away from the xenos touching him.
			var c := tide.contact[m.id]; var against := maxf(-(to / l).dot(Vector2(c.x, c.y)), 0.0)
			want /= 1.0 + CROWD * against
	m.vel = m.vel.lerp(want, 1.0 - exp(-9.0 * dt)); var was := p
	if m.vel.length() > 0.02: _shift(m, m.vel * dt)
	var went := Vector2(m.pos.x, m.pos.z).distance_to(was)
	m.step += went * 1.9
	if not m.path.is_empty() and went < 0.15 * dt:
		m.stuck += dt
		if m.stuck > 3.0: m.path.clear()
	else: m.stuck = 0.0

func _fight(m: Marine, dt: float) -> void:
	m.cool -= dt; m.flash -= dt
	var t := tide.tpos[m.id]; var face := m.yaw
	if t.w > 0.5: face = atan2(-(t.x - m.pos.x), -(t.z - m.pos.z))
	elif m.vel.length() > 0.5: face = atan2(-m.vel.x, -m.vel.y)
	var d := angle_difference(m.yaw, face); m.yaw += clampf(d, -TURN * dt, TURN * dt)
	if t.w > 0.5 and absf(angle_difference(m.yaw, face)) < 0.15 and m.cool <= 0.0 and tide.shots.size() < 32:
		m.cool = 1.0 / FIRE_RATE * _rng.randf_range(0.85, 1.15); _shot_id = (_shot_id + 1) % 100000; _by_shot[_shot_id] = m
		var o := m.pos + Vector3(0, 1.6, 0)
		tide.shots.append(Vector4(o.x, o.y, o.z, m.id)); tide.shots.append(Vector4(_rng.randfn(0, SPREAD), _rng.randfn(0, SPREAD), _shot_id, RANGE + 5.0))

func _on_hit(id: int, agent: int, pos: Vector3, vel: Vector3, kind: int) -> void:
	var m: Marine = _by_shot.get(id); _by_shot.erase(id)
	if m == null or kind < 0: return
	m.fired += 1; m.flash = 0.045
	if kind == 1: hits += 1
	else: misses += 1
	var from := m.body.to_global(m.muzzle.position); var fly := from.distance_to(pos) / BOLT_SPEED
	if kind == 0:                        # a miss ends where it meets the ground
		var d := (pos - from) / 24.0
		for k in range(1, 25):
			var q := from + d * k
			if q.y < field.ground(q.x, q.z): pos = q; break
		fly = from.distance_to(pos) / BOLT_SPEED
	_bolts.append([from, pos + vel * fly, war.clock, fly, agent, kind])

func _upload() -> void:
	for m in men:
		tide.marines[m.id * 2] = Vector4(m.pos.x, m.pos.y, m.pos.z, 0.0 if m.down else RADIUS)
		tide.marines[m.id * 2 + 1] = Vector4(-sin(m.yaw), -cos(m.yaw), RANGE, lerpf(NOTICE.x, NOTICE.y, m.noise))

func draw(delta: float) -> void:
	for m in men:
		m.body.position = m.pos; m.body.rotation = Vector3(-m.fall * m.fall * PI * 0.47, m.yaw, 0)
		if m.down: m.body.position.y += 0.35 * m.fall
		var sw := sin(m.step) * 0.6 * clampf(m.vel.length() / 2.5, 0.0, 1.0)
		m.legs[0].rotation.x = sw; m.legs[1].rotation.x = -sw
		m.ring.material_override = _rings[2] if m.calm < 0.15 else _rings[1 if m.selected else 0]
		m.ring.position = m.pos + Vector3(0, 0.15, 0)
		m.muzzle.visible = m.flash > 0.0; m.light.light_energy = 5.0 if m.flash > 0.0 else 0.0
	for i in _mm.instance_count:
		if i < _bolts.size():
			var b: Array = _bolts[i]; var d: Vector3 = b[1] - b[0]; var l := d.length(); var u := clampf((war.clock - b[2]) / maxf(b[3], 0.001), 0.0, 1.0)
			var len := minf(l, 3.5); var at: Vector3 = b[0] + d * u * (1.0 - len / maxf(l, 0.01)) + d / maxf(l, 0.01) * len * 0.5
			_mm.set_instance_transform(i, Transform3D(Basis.looking_at(d if l > 0.01 else Vector3.FORWARD).scaled_local(Vector3(1, 1, len)), at))
		else: _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -90, 0)))
	for k in range(_marks.size() - 1, -1, -1):
		var q: Array = _marks[k]; q[1] -= delta; q[0].scale = Vector3.ONE * maxf(q[1] / 0.8, 0.01)
		if q[1] <= 0.0: q[0].queue_free(); _marks.remove_at(k)
