class_name War extends Node3D
## The war without you: 3 lines x 16 sections of guardsmen, their fire, artillery, collapse and retreat.
## All tuning numbers are ours: first guesses, tuned by watching.

const S := Field.SECTORS
const PER := 60                 # guardsmen per section
const RANGE := 95.0             # m
const RATE := 1.0               # kills per second per man at full effect
const LOSS := 0.0075            # men lost per second per xenos in contact
const BREAK := 0.3              # section runs below this share of its men
const RUN := 6.4                # m/s
const INFLOW := 1300.0          # xenos per second at the start
const INFLOW_GROW := 5.0        # added every second
const INFLOW_MAX := 3200.0
const WALL_HP := 9000.0         # xeno-seconds of contact

var field: Field
var tide: Tide
var rng: RandomNumberGenerator
var clock := 0.0
var ammo_time := 0.0              # seconds until the guns are nearly dry; 0 = supplies hold
var hive: Hive                    # null = the old tide, a fixed inflow
var held := PackedByteArray()
var men := PackedInt32Array()
var wall_hp := PackedFloat32Array()
var log_lines: Array[String] = []

var g_pos := PackedVector3Array()
var g_state := PackedByteArray()     # 0 dead, 1 holding, 2 running, 3 gone
var g_sec := PackedInt32Array()
var g_seed := PackedFloat32Array()
var g_tgt := PackedVector3Array()
var _runners: Array[int] = []
var _members: Array = []
var _loss := PackedFloat32Array()
var _targets: Array = []
var _fire_by: Array = []

var _mm: MultiMesh
var _tr: MultiMesh
var _bl: MultiMesh
var _mats: Array[ShaderMaterial] = []
var _bi := 0
var _next_shell := 0.0
var _shells: Array = []
var _turn := 0
var _acc := 0.0
var _lights: Array[OmniLight3D] = []

func _multi(mesh: Mesh, count: int, shader: String) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-600, -30, -600), Vector3(1200, 300, 1000))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	var m := Shapes.mat(shader); mi.material_override = m; _mats.append(m); add_child(mi)
	return mm

func setup(f: Field, t: Tide, r: RandomNumberGenerator) -> void:
	field = f; tide = t; rng = r
	var n := 3 * S * PER
	held.resize(48); held.fill(1); men.resize(48); wall_hp.resize(48); wall_hp.fill(WALL_HP); _loss.resize(48)
	for i in 48: _members.append([]); _targets.append([]); _fire_by.append({})
	_mm = _multi(Shapes.guard(), n, "res://shaders/guard.gdshader")
	_tr = _multi(Shapes.quad(0, -1), n, "res://shaders/tracer.gdshader")
	_bl = _multi(Shapes.quad(-1, -1), 320, "res://shaders/blast.gdshader")
	for i in n:
		var sec := i / PER
		g_sec.append(sec); g_state.append(1); g_seed.append(rng.randf()); g_tgt.append(Vector3.ZERO)
		g_pos.append(_post(sec)); _members[sec].append(i); men[sec] += 1
		_draw(i); _tracer(i, false)
	for i in 320: _bl.set_instance_custom_data(i, Color(-1000, 0, 0, 1))
	for i in 18:                 # standing smoke columns
		var p := Vector3(rng.randf_range(-390, 390), 0, rng.randf_range(-330, 210)); p.y = field.ground(p.x, p.z)
		_blast_fx(p, rng.randf_range(35, 80), 1e6, true)
	for i in 10:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.55, 0.2); l.omni_range = 38; l.light_energy = 0; l.shadow_enabled = false
		add_child(l); _lights.append(l)

func _post(sec: int) -> Vector3:
	var line := sec / S; var x := -400.0 + (sec % S) * 50.0 + rng.randf_range(1, 49)
	x = clampf(x, -388, 388)
	if line == 2:
		for g: float in Field.GATES:
			if absf(x - g) < Field.GATE_HALF: return Vector3(x, 0.0, 164.0 + rng.randf() * 6.0)
		return Vector3(x, Field.WALL_H, 160.0 + rng.randf_range(-1.6, 1.8))
	var z := field.line_z(line, x) + rng.randf_range(-1.2, 0.9)
	return Vector3(x, field.ground(x, z) + 0.35, z)

func _draw(i: int) -> void:
	var st := g_state[i]; var s := g_seed[i]; var b := Basis(Vector3.UP, (s - 0.5) * 0.7)
	var p := g_pos[i]
	if st == 0: b = Basis(Vector3.UP, s * TAU) * Basis(Vector3.RIGHT, PI * 0.5); p.y += 0.2
	elif st == 2: b = Basis(Vector3.UP, PI + (s - 0.5) * 0.5)
	elif st == 3: b = Basis().scaled(Vector3.ONE * 0.0001); p.y = -50
	_mm.set_instance_transform(i, Transform3D(b, p))
	_mm.set_instance_custom_data(i, Color(s, 1.0 if st == 2 else 0.0, 0, 1.0 if st == 0 else 0.0))

func _tracer(i: int, on: bool) -> void:
	var o := g_pos[i] + Vector3(0.1, 1.36, -1.0)
	var heavy := i % PER < 3
	_tr.set_instance_transform(i, Transform3D(Basis(g_tgt[i] - o, Vector3.UP, Vector3.BACK), o))
	_tr.set_instance_custom_data(i, Color(g_seed[i], 0.15 if heavy else 0.55 + g_seed[i] * 0.5, 1.0 if heavy else 0.0, 1.0 if on else 0.0))

func _blast_fx(p: Vector3, size: float, life: float, column := false) -> void:
	var i := _bi
	if column: _bi += 1
	else:
		if _bi < 18: _bi = 18
		i = _bi; _bi = 18 + (_bi - 17) % 302
	_bl.set_instance_transform(i, Transform3D(Basis(), p))
	_bl.set_instance_custom_data(i, Color(-500.0 if column else clock, size, rng.randf(), life))

func explode(p: Vector3, r: float, heavy := false) -> void:
	p.y = field.ground(p.x, p.z)
	tide.blasts.append(Vector4(p.x, p.y, p.z, r))
	if hive: hive.blast(p, r, heavy)
	_blast_fx(p, r * 2.1, rng.randf_range(3.0, 5.0))
	var best := _lights[0]
	for l in _lights: if l.light_energy < best.light_energy: best = l
	best.position = p + Vector3(0, 4, 0); best.light_energy = 14.0

func step(dt: float) -> void:
	clock += dt
	for m in _mats: m.set_shader_parameter("t", clock)
	for l in _lights: l.light_energy *= exp(-7.0 * dt)
	var inflow := hive.inflow(dt) if hive else minf(INFLOW + INFLOW_GROW * clock, INFLOW_MAX)
	tide.spawn_p = clampf(inflow * dt / maxf(tide.ready_count, 1.0), 0.0, 1.0)
	_acc += dt * 48.0 * 5.0            # every section thinks 5 times a second, spread over frames
	var budget := mini(int(_acc), 48); _acc = minf(_acc - budget, 48.0)
	for k in budget:
		_think(_turn, 0.2); _turn = (_turn + 1) % 48
	_artillery(dt)
	_run(dt)

func _think(sec: int, dt: float) -> void:
	for c in _fire_by[sec]: tide.fire[c] = maxf(tide.fire[c] - _fire_by[sec][c], 0.0)
	_fire_by[sec].clear()
	if not held[sec]: return
	var line := sec / S; var x0 := -400.0 + (sec % S) * 50.0; var z0: float = Field.LINE_Z[line]
	var a := Tide.cell(x0 - 25.0, z0 - RANGE); var b := Tide.cell(x0 + 74.0, z0 + 4.0)
	var cells: Array = []; var ws: Array = []; var sum := 0.0
	for j in range(a.y, b.y + 1):
		var d := absf(z0 - (j * 8.0 - 496.0)); var fall := 1.0 / (1.0 + d * d / 900.0)
		for i in range(a.x, b.x + 1):
			var c := tide.coarse[j * Tide.CW + i]
			if c > 0:
				var w := c * fall; cells.append(j * Tide.CW + i); ws.append(w); sum += w
	var on := sum > 0.5
	if on:
		var k := men[sec] * RATE * ammo() * minf(1.0, sum / 25.0) / sum
		for i in cells.size():
			var v: float = ws[i] * k; tide.fire[cells[i]] += v; _fire_by[sec][cells[i]] = v
	for q in 12:                         # a dozen men pick a new target each turn
		if _members[sec].is_empty(): break
		var i: int = _members[sec][rng.randi() % _members[sec].size()]
		if on:
			var r := rng.randf() * sum; var c := 0
			while c < ws.size() - 1 and r > ws[c]: r -= ws[c]; c += 1
			var cell: int = cells[c]
			var tx := (cell % Tide.CW) * 8.0 - 450.0 + rng.randf() * 8.0; var tz := (cell / Tide.CW) * 8.0 - 500.0 + rng.randf() * 8.0
			g_tgt[i] = Vector3(tx, field.ground(tx, tz) + 0.7, tz)
		_tracer(i, on and g_tgt[i] != Vector3.ZERO)
	# Contact: xenos in the cells the section stands in.
	var press := 0
	var p := Tide.cell(x0 + 1.0, z0 - (8.0 if line < 2 else 10.0)); var q := Tide.cell(x0 + 49.0, z0 + 4.0)
	for j in range(p.y, q.y + 1):
		for i in range(p.x, q.x + 1): press += tide.coarse[j * Tide.CW + i]
	_loss[sec] += press * LOSS * dt * (0.35 if line == 2 else 1.0)
	if line == 2: wall_hp[sec] -= press * dt
	while _loss[sec] >= 1.0 and not _members[sec].is_empty():
		_loss[sec] -= 1.0
		var m: Array = _members[sec]; var ix := rng.randi() % m.size(); var g: int = m[ix]
		m[ix] = m[-1]; m.pop_back(); _kill(g); men[sec] -= 1
	if men[sec] < PER * BREAK or (line == 2 and wall_hp[sec] <= 0.0): _fall(sec)

func _kill(i: int) -> void:
	g_state[i] = 0; _draw(i); _tracer(i, false)

func _fall(sec: int) -> void:
	held[sec] = 0; field.open_section(sec); tide.flags_changed()
	var line := sec / S; var s := sec % S
	log_lines.append("%d:%02d  Line %d, sector %d has fallen" % [int(clock) / 60, int(clock) % 60, line + 1, s + 1])
	for i: int in _members[sec]:
		g_state[i] = 2; _tracer(i, false); _runners.append(i)
		g_sec[i] = _refuge(line, s)
	_members[sec].clear(); men[sec] = 0
	if line == 2:
		field.collapse_wall(s, rng)
		for k in 6: _blast_fx(Vector3(-400 + s * 50 + k * 9.0 + 2, 1, 160), 11, 4.5)

func _refuge(line: int, s: int) -> int:
	if line == 2: return -1
	for d in S:
		for sg in [1, -1]:
			var q: int = s + d * sg
			if q >= 0 and q < S and held[(line + 1) * S + q]: return (line + 1) * S + q
	return _refuge(line + 1, s)

func _run(dt: float) -> void:
	for k in range(_runners.size() - 1, -1, -1):
		var i := _runners[k]; var p := g_pos[i]; var sec := g_sec[i]
		if sec >= 0 and not held[sec]: sec = _refuge(sec / S, sec % S); g_sec[i] = sec
		var goal := Vector3(p.x, 0, 230)
		if sec >= 0:
			var line := sec / S; var sx := -375.0 + (sec % S) * 50.0
			goal = Vector3(clampf(p.x, sx - 23, sx + 23), 0, field.line_z(line, p.x) if line < 2 else 168.0)
			if line == 2 and p.z < 164.0: goal.x = _gate(p.x)
		var to := Vector3(goal.x - p.x, 0, goal.z - p.z)
		if sec >= 0 and sec / S == 2 and p.z < 154.0 and absf(to.x) > 5.0: to.z = minf(to.z, maxf(150.0 - p.z, 0.0))
		if to.length() < 1.5 or p.z > 226.0:
			_runners.remove_at(k)
			if sec < 0: g_state[i] = 3
			else: g_state[i] = 1; g_pos[i] = _post(sec); _members[sec].append(i); men[sec] += 1
			_draw(i); continue
		p += to.normalized() * (RUN + g_seed[i]) * dt; p.y = field.ground(p.x, p.z); g_pos[i] = p
		var c := Tide.cell(p.x, p.z)
		var crowd := tide.coarse[c.y * Tide.CW + c.x]
		if crowd > 8 and rng.randf() < crowd * 0.012 * dt: _kill(i); _runners.remove_at(k); continue
		_draw(i)

func _gate(x: float) -> float:
	var b: float = Field.GATES[0]
	for g: float in Field.GATES: if absf(g - x) < absf(b - x): b = g
	return b

func _artillery(dt: float) -> void:
	var guns := 0
	for s in S: guns += held[32 + s]
	_next_shell -= dt
	if _next_shell <= 0.0 and guns > 0:
		_next_shell = rng.randf_range(0.10, 0.42) * 16.0 / guns
		var best := -1; var bc := 0
		for k in 10:
			var i := rng.randi_range(8, Tide.CW - 9); var j := rng.randi_range(20 if hive == null else 46, 80)
			var x := i * 8.0 - 446.0; var z := j * 8.0 - 496.0; var c := tide.coarse[j * Tide.CW + i]
			if c > bc and not _friendly(x, z): bc = c; best = j * Tide.CW + i
		if best >= 0:
			_shells.append([clock + rng.randf_range(0.2, 0.9), Vector3((best % Tide.CW) * 8.0 - 446.0 + rng.randf_range(-6, 6), 0, (best / Tide.CW) * 8.0 - 496.0 + rng.randf_range(-6, 6)), rng.randf_range(5.5, 11.0)])
	for k in range(_shells.size() - 1, -1, -1):
		if clock >= _shells[k][0]: explode(_shells[k][1], _shells[k][2]); _shells.remove_at(k)

func _friendly(x: float, z: float) -> bool:
	var s := clampi(int((x + 400.0) / 50.0), 0, 15)
	for l in 3:
		if absf(z - Field.LINE_Z[l]) < 30.0:
			for d in [-1, 0, 1]:
				if s + d >= 0 and s + d < S and held[l * S + s + d]: return true
	return z > 185.0

func ammo() -> float:
	if ammo_time <= 0.0: return 1.0
	return clampf(1.0 - clock / ammo_time, 0.12, 1.0)

func line_men(l: int) -> int:
	var t := 0
	for s in S: t += men[l * S + s]
	return t

func line_held(l: int) -> int:
	var t := 0
	for s in S: t += held[l * S + s]
	return t
