class_name Lab extends Node3D
## Two identical trenches, the same swarm against each. One swarm has a Warrior. Can you tell which, without colours?

var inflow := 42.0              # bugs per second on each side
const RANGE := 105.0            # m around the Warrior where bugs think
const WARRIOR_HP := 260.0       # heavy rounds; a mortar shell does 20, yours kills
const WARRIOR_SPEED := 5.0
const RETURN := 30.0            # s before another Warrior comes
const RUSH := 14.0              # s a rush lasts: 9 until the last have started, the rest to finish it
var patience := 90.0            # longest wait before the next one
var enough := 1400              # bugs waiting in cover that make him go at once

var field: LabField
var swarm: Swarm
var sides: Array[Trench] = []
var cam: FlyCam
var clock := 0.0
var toughness := 10.0            # blows a man takes; a gun crew twice that
var paused := false
var rate := 1.0
var led_side := 0               # -1 none, 2 both
var fixed := 0.0                # tests: a set time step, so results don't hang on the frame rate
var tint := false
var warriors: Array[Dictionary] = []
var rushes := 0
var sizes: Array[int] = []      # bugs waiting when each rush was called
var hud: Array[Label] = []
var help: Label
var top: Label
var ui: CanvasLayer
var _men: MultiMesh
var _tr: MultiMesh
var _bl: MultiMesh
var _mats: Array[ShaderMaterial] = []
var _ti := 0
var _bi := 0
var _shells: Array = []
var _light: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()

func arg(name_: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + name_ + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, arg("shadows", "1") == "1")
	var r := RandomNumberGenerator.new(); r.seed = 40000
	inflow = float(arg("inflow", str(inflow)))
	enough = int(arg("enough", str(enough))); patience = float(arg("patience", str(patience))); toughness = float(arg("hp", str(toughness))); Trench.GUN_RATE = float(arg("gunrate", str(Trench.GUN_RATE)))
	var pre := arg("prefill", "")
	field = LabField.new(); add_child(field); field.build(r); _rng.seed = 5
	led_side = {"left": 0, "right": 1, "none": -1, "both": 2}.get(arg("led", ""), randi() % 2)
	swarm = Swarm.new(); add_child(swarm); if pre != "": swarm.prefill = float(pre)
	swarm.setup(field); swarm.on_shots = _landed; swarm._frame = int(arg("seed", str(randi() % 1000))) * 100003 % 1000000007
	_men = _multi(Shapes.guard(), Trench.MEN * 2, "res://shaders/guard.gdshader"); _tr = _multi(Shapes.quad(0, -1), 700, "res://shaders/round.gdshader"); _bl = _multi(Shapes.quad(-1, -1), 120, "res://shaders/blast.gdshader")
	for i in 700: _tr.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	for i in 120: _bl.set_instance_custom_data(i, Color(-1000, 0, 0, 1))
	for i in 6:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.55, 0.2); l.omni_range = 30; l.light_energy = 0; add_child(l); _light.append(l)
	for s in 2:
		var t := Trench.new(); sides.append(t); t.setup(self, s)
		for i in Trench.MEN: _man(t.first + i, false)
		if led_side == s or led_side == 2: warriors.append(_warrior(s))
	cam = FlyCam.new(); cam.ground = field.ground; cam.trench_z = func(x: float) -> float: return field.line_z(0, x)
	add_child(cam); cam.make_current(); cam.far_out = 330.0; cam.set_tactical(true); _overview(); cam._place(1.0); _hud(); colours(arg("tint", "0") == "1")
	var tst := arg("test", ""); if tst != "": add_child((load("res://tests/%s.gd" % tst) as GDScript).new())

func _overview() -> void: cam.focus = Vector3(0, 0, -62); cam.dist = 285.0; cam.turn = 0.0

func _multi(mesh: Mesh, count: int, shader: String) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-600, -30, -600), Vector3(1200, 300, 1000))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var m := Shapes.mat(shader); mi.material_override = m; _mats.append(m); add_child(mi); return mm

func gun_model() -> Node3D:
	var n := Node3D.new(); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.05, 0.05, 0.055); m.metallic = 0.6; m.roughness = 0.4
	for b: Array in [[Vector3(0, 0, -0.9), Vector3(0.22, 0.24, 2.4)], [Vector3(0, -0.1, 0.3), Vector3(0.45, 0.5, 0.9)]]:
		var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = b[1]; mi.mesh = x; mi.material_override = m; mi.position = b[0]; n.add_child(mi)
	add_child(n); return n

func _man(i: int, dead: bool) -> void:
	var t := sides[i / Trench.MEN]; var p := t.pos[i % Trench.MEN]; var s := fposmod(i % Trench.MEN * 0.618, 1.0)
	var b := Basis(Vector3.UP, (s - 0.5) * 0.7)
	if dead: b = Basis(Vector3.UP, s * TAU) * Basis(Vector3.RIGHT, PI * 0.5); p.y -= 0.9
	_men.set_instance_transform(i, Transform3D(b, p)); _men.set_instance_custom_data(i, Color(s, 0, 0, 1.0 if dead else 0.0))

func man_down(i: int) -> void: _man(i, true)
func man_gone(i: int) -> void: _men.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))

var fired := 0
var hits := 0
var steps := 0
func fire(o: Vector3, d: Vector3, far: float, punch: float, s: int) -> void:
	fired += 1; swarm.rays.append(Vector4(o.x, o.y, o.z, far)); swarm.rays.append(Vector4(d.x, d.y, d.z, punch)); swarm.shots.append([o, d, far, punch, s])

func _landed(sent: Array, dist: Array) -> void:
	for i in sent.size():
		hits += int(dist[i] >= 0.0)
		var o: Vector3 = sent[i][0]; var d: Vector3 = sent[i][1]; var heavy: bool = sent[i][3] > 0.0; var end: float = dist[i] if dist[i] >= 0.0 else sent[i][2]
		if heavy: end = minf(end + 3.0, sent[i][2])
		for w in warriors:              # rounds that reach him hurt him
			if not w.alive or w.side != sent[i][4]: continue
			var e: Vector3 = w.body.position + Vector3(0, 1.8, 0) - o; var t := e.dot(d)
			if t > 0.0 and t < end + 1.0 and (e - d * t).length() < 1.6: _hurt(w, 1.0 if heavy else 0.25)
		_tr.set_instance_transform(_ti, Transform3D(Basis(d * end, Vector3.UP, Vector3.BACK), o)); _tr.set_instance_custom_data(_ti, Color(clock, maxf(end / 260.0, 0.03), 1.0 if heavy else 0.0, 0)); _ti = (_ti + 1) % 700

func shell(p: Vector3, r: float, delay: float, heavy: bool) -> void: _shells.append([clock + delay, p, r, heavy])

func _explode(p: Vector3, r: float, heavy: bool) -> void:
	p.y = field.ground(p.x, p.z); swarm.blasts.append(Vector4(p.x, p.y, p.z, r))
	_bl.set_instance_transform(_bi, Transform3D(Basis(), p)); _bl.set_instance_custom_data(_bi, Color(clock, r * 2.1, _rng.randf(), _rng.randf_range(2.5, 4.0))); _bi = (_bi + 1) % 120
	var best := _light[0]
	for l in _light: if l.light_energy < best.light_energy: best = l
	best.position = p + Vector3(0, 4, 0); best.light_energy = 12.0
	for w in warriors: if w.alive and Vector2(w.pos.x - p.x, w.pos.y - p.z).length() < r + 1.0: _hurt(w, 999.0 if heavy else 20.0)

# --- the Warrior: walks up through dead ground, stays in cover close behind the front, calls the rushes

func _warrior(s: int) -> Dictionary:
	var b := Shapes.synapse(0); add_child(b); (b.get_child(1) as OmniLight3D).light_energy = 0.0
	((b.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.08
	var w := {"side": s, "body": b, "wait": 0.0, "fall": 0.0}; _arrive(w); w.pos.y = -150.0; return w

func _arrive(w: Dictionary) -> void:
	w.merge({"alive": true, "hp": WARRIOR_HP, "pos": Vector2(LabField.CX[w.side], -212.0), "path": PackedVector2Array(), "plan": 0.0, "rush": 0.0, "since": 0.0, "forward": false}, true); w.body.rotation = Vector3.ZERO

func _hurt(w: Dictionary, d: float) -> void:
	w.hp -= d
	if w.hp <= 0.0 and w.alive: w.alive = false; w.wait = RETURN; w.fall = 0.0; w.died = clock

func _walk(w: Dictionary, dt: float) -> void:
	w.plan -= dt
	if w.plan <= 0.0 and not swarm.vis.is_empty():
		w.plan = 9999.0; var lost: bool = sides[w.side].lost_at >= 0.0; var goal := Vector2(LabField.CX[w.side], 8.0)
		if not lost:                # deepest cover 34..52 m from the trench, near the middle
			var best := -1e9
			for u in range(-40, 41, 2):
				for z in range(-54, -33, 2):
					var c := field.cell_of(Vector2(LabField.CX[w.side] + u, z)); var hid := 0
					for b in range(-2, 3): for a in range(-2, 3): hid += int(swarm.vis[(c.y + b) * Field.GW + c.x + a] == 0)
					var v := hid - absf(u) * 0.12
					if v > best: best = v; goal = Vector2(LabField.CX[w.side] + u, z)
		for j in range(130, 256):
			for i in range(int((LabField.CX[w.side] - 78 + 450) / 2), int((LabField.CX[w.side] + 78 + 450) / 2)):
				field.nav.set_point_weight_scale(Vector2i(i, j), 1.0 + 12.0 * _bits(swarm.vis[j * Field.GW + i]))
		w.path = field.route_quiet(w.pos, goal)
	if not w.path.is_empty():
		var to: Vector2 = w.path[0] - w.pos
		if to.length() < 1.0: w.path = w.path.slice(1)
		else: w.pos += to.normalized() * WARRIOR_SPEED * dt; w.body.rotation.y = lerp_angle(w.body.rotation.y, atan2(to.x, to.y), 1.0 - exp(-6.0 * dt))
	else: w.forward = true; w.body.rotation.y = lerp_angle(w.body.rotation.y, 0.0, 1.0 - exp(-3.0 * dt))
	w.since += dt; w.rush -= dt
	var waiting := swarm.waiting(w.side)
	if w.rush <= 0.0 and w.forward and w.since > 3.0 and (waiting > enough or (w.since > patience and waiting > enough * 0.6)): w.rush = RUSH; w.since = -RUSH; rushes += 1; sizes.append(waiting)

func _bits(m: int) -> int:
	var t := 0
	while m: t += m & 1; m >>= 1
	return t

func step(dt: float) -> void:
	clock += dt; steps += 1
	for m in _mats: m.set_shader_parameter("t", clock)
	for l in _light: l.light_energy *= exp(-7.0 * dt)
	for t in sides: t.step(dt)
	for k in range(_shells.size() - 1, -1, -1):
		if clock >= _shells[k][0]: _explode(_shells[k][1], _shells[k][2], _shells[k][3]); _shells.remove_at(k)
	swarm.rush = Vector2.ZERO
	for k in 4: swarm.nodes[k] = Vector4()
	for k in warriors.size():
		var w := warriors[k]; var g := field.ground(w.pos.x, w.pos.y)
		if w.alive:
			var was: bool = sides[w.side].lost_at >= 0.0
			if was and not w.get("told", false): w.told = true; w.plan = 0.0
			_walk(w, dt); w.body.position = Vector3(w.pos.x, g, w.pos.y); w.body.visible = true
			swarm.nodes[w.side] = Vector4(w.pos.x, w.pos.y, RANGE, 1); if w.rush > 0.0: swarm.rush[w.side] = RUSH - w.rush + 0.01
		else:
			w.fall += dt; w.wait -= dt; w.body.rotation.x = -minf(w.fall * 3.0, 1.5); w.body.position.y = g + 0.6
			if w.wait <= 0.0: _arrive(w)
	swarm.men.clear(); swarm.guns.clear()
	for t in sides:
		for i in Trench.MEN: var p := t.pos[i]; swarm.men.append(Vector4(p.x, p.y, p.z, 0.0 if t.hp[i] <= 0.0 else (2.0 if i in [7, 22, 37] else 1.0)))
	for t in sides:
		for g in t.guns: swarm.guns.append(Vector4(g.eye.x, g.eye.y, g.eye.z, float(t.hp[g.man] > 0.0))); swarm.guns.append(Vector4(sin(g.yaw), -cos(g.yaw), Trench.GUN_ARC, float(g.on)))
	for s in 2: swarm.spawn_p[s] = clampf(inflow * dt / maxf(swarm.ready_(s), 1.0), 0.0, 1.0) if clock > 0.3 else 0.0
	swarm.taken = int(sides[0].lost_at >= 0.0) + 2 * int(sides[1].lost_at >= 0.0)
	swarm.step(dt)

func colours(on: bool) -> void: tint = on; (swarm.material_override as ShaderMaterial).set_shader_parameter("tint", 1.0 if on else 0.0)

func _hud() -> void:
	ui = CanvasLayer.new(); add_child(ui)
	var mk := func(preset: int, p: Vector2, size_: int, al: int) -> Label:
		var l := Label.new(); l.set_anchors_preset(preset); l.position += p; l.add_theme_font_size_override("font_size", size_); l.horizontal_alignment = al; l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); ui.add_child(l); return l
	hud = [mk.call(Control.PRESET_TOP_LEFT, Vector2(16, 12), 18, 0), mk.call(Control.PRESET_TOP_RIGHT, Vector2(-250, 12), 18, 0)]
	top = mk.call(Control.PRESET_CENTER_TOP, Vector2(-250, 12), 18, 1); top.size.x = 500
	help = mk.call(Control.PRESET_BOTTOM_LEFT, Vector2(16, -62), 16, 0)
	help.text = "Left click: a shell where you point (kills the Warrior)   V show who is led   R start again, sides shuffled   L the whole front\nWASD pan   Wheel zoom   Q/E turn   C both trenches   F free camera   Space pause   T speed   H hide text"

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match (e as InputEventKey).physical_keycode:
		KEY_SPACE: paused = not paused
		KEY_T: rate = 1.0 if rate >= 4.0 else rate * 2.0
		KEY_F: cam.set_tactical(not cam.tactical)
		KEY_C: _overview()
		KEY_V: colours(not tint)
		KEY_R: get_tree().reload_current_scene()
		KEY_L: get_tree().change_scene_to_file("res://scenes/main.tscn")
		KEY_H: for l: Label in [hud[0], hud[1], top, help]: l.visible = not l.visible

func _unhandled_input(e: InputEvent) -> void:
	if cam.tactical and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: shell(cam.ground_at(e.position), 7.0, 0.9, true)

func _process(delta: float) -> void:
	if not paused: for i in int(rate): step(minf(delta, 1.0 / 30.0) if fixed <= 0.0 else fixed)
	for s in 2:
		var t := sides[s]
		hud[s].text = "%s TRENCH\nMen  %d / %d\nMachine guns  %d / 3\nBugs killed  %d\n%s" % [["LEFT", "RIGHT"][s], t.alive(), Trench.MEN, t.firing(), swarm.killed(s), "LOST at %d:%02d" % [int(t.lost_at) / 60, int(t.lost_at) % 60] if t.lost_at >= 0.0 else "Holding"]
	top.text = "%d:%02d%s\nOne of these swarms has a Warrior" % [int(clock) / 60, int(clock) % 60, "  PAUSED" if paused else ("  x%d" % int(rate) if rate > 1.0 else "")]
