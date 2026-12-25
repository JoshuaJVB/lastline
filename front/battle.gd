class_name Battle extends Node3D
## The swarm against the Guard on the new ground. Nobody commands it. Numbers are ours.

var inflow := 2600.0            # bugs a second along the whole front (the side-by-side test: 42 on 150 m, more here: there are reserves)
const LEADERS := 4
const RANGE := 105.0
const HP := 260.0
const SPEED := 5.0
const RETURN := 40.0            # s before a dead one is replaced
const RUSH := 44.0              # s: 34 until the last have started, the rest to get there
const PATIENCE := 60.0
var enough := 1600              # bugs in cover that make one go at once
const STORM := 70.0             # bugs waiting for every man in a strongpoint before a creature storms it; with fewer it sends them past, where the fewest guns can hit
const TUBE_EVERY := 3.5         # s between shells from one pit
const SHELL_R := 6.5
const SALVO_EVERY := 11.0       # s between salvoes of one battery of four field guns
const FIELD_R := 10.0           # m a field gun's shell kills over; a mortar's 6.5
const FLIGHT := 3.0             # s a field gun's shell is in the air: nobody can hit what has moved on

var land: Land
var plan: Defence
var horde: Horde
var men: Garrison
var clock := 0.0
var steps := 0
var leaders: Array[Dictionary] = []
var paused := false
var rate := 1.0
var fixed := 0.0
var nervy := 1.0
var fear := true                 # for tests: nobody loses his nerve
var idle := false                # for tests: nobody carries anything
var belt := 0.0                  # for tests: rounds beside each gun, 0 = as usual
var rushes := 0
var went := [0, 0, 0]            # rushes at a trench, at a strongpoint, past one
var news: Array[String] = []
var over := false
var _look := 0.0
var _men: MultiMesh
var _dead: MultiMesh
var _load: MultiMesh             # crates on backs
var _bear: MultiMesh             # second bearers, and the man between them
var _poles: MultiMesh
var looks: Looks
var _heap: MultiMesh             # crates at the forward dumps and beside the guns: as many as there are
var _heaps: Array[Transform3D] = []
var _tr: MultiMesh
var _bl: MultiMesh
var _mats: Array[ShaderMaterial] = []
var _ti := 0
var _bi := 0
var _di := 0
var _shells: Array = []
var _tubes: Array = []
var _light: Array[OmniLight3D] = []
var _guns: Array[Node3D] = []
var _field: Array[Node3D] = []   # the field guns' barrels, which kick back
var _bats: Array = []
var _cues: Array = []            # muzzle flashes to come: when, which gun
var fired := [0, 0]              # salvoes on crowds in sight, salvoes on woods and gullies off the map
var _bars: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()

func setup(l: Land, p: Defence, seed_: int) -> void:
	land = l; plan = p; rng.seed = seed_
	land.nav.region = Rect2i(0, 0, Field.GW, Land.ROWS); land.nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS; land.nav.update()
	for k in land.flags.size(): land.flags[k] = land.wood[k]
	horde = Horde.new(); add_child(horde); horde.setup(land); horde.on_shots = _landed; horde._frame = seed_ * 100003 % 1000000007
	(horde.material_override as ShaderMaterial).set_shader_parameter("tint", 0.0)
	horde.prefill = inflow * 20.0 / horde.n
	_men = _multi(Shapes.guard(), Garrison.MAX, "res://shaders/guard.gdshader"); _dead = _multi(Shapes.guard(), 1200, "res://shaders/guard.gdshader")
	_tr = _multi(Shapes.quad(0, -1), 1500, "res://shaders/round.gdshader"); _bl = _multi(Shapes.quad(-1, -1), 160, "res://shaders/blast.gdshader")
	var away := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -80, 0))
	for i in 1200: _dead.set_instance_transform(i, away)
	for i in 1500: _tr.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	for i in 160: _bl.set_instance_custom_data(i, Color(-1000, 0, 0, 1))
	for i in 8: var o := OmniLight3D.new(); o.light_color = Color(1.0, 0.55, 0.2); o.omni_range = 30; o.light_energy = 0; add_child(o); _light.append(o)
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.05, 0.05, 0.055); iron.roughness = 0.4; iron.metallic = 0.6
	for g in plan.guns:
		var n := Node3D.new(); n.position = g.pos; add_child(n); _guns.append(n)
		for b: Array in [[Vector3(0, 0, -1.3), Vector3(0.22, 0.24, 2.4)], [Vector3(0, -0.1, 0.3), Vector3(0.45, 0.5, 0.9)]]:
			var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = b[1]; mi.mesh = x; mi.material_override = iron; mi.position = b[0]; n.add_child(mi)
	var bag := StandardMaterial3D.new(); bag.albedo_color = Color(0.30, 0.25, 0.17); bag.roughness = 0.9
	for i in 11: var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(0.9, 1.5, 2.6); mi.mesh = x; mi.material_override = bag; mi.visible = false; add_child(mi); _bars.append(mi)
	for m in plan.mortars: _tubes.append({"pos": m, "cool": rng.randf_range(2.0, 6.0), "cell": -1, "miss": 0.0})
	for a in plan.artillery.size():
		var n := Node3D.new(); n.position = plan.artillery[a] - Vector3(0, 1.0, 0); n.position.y = land.ground(n.position.x, n.position.z); add_child(n)
		var tube := Node3D.new(); tube.position = Vector3(0, 1.5, 0); tube.rotation.x = 0.5; n.add_child(tube); _field.append(tube)
		for b: Array in [[tube, Vector3(0, 0, -2.2), Vector3(0.34, 0.34, 4.6)], [tube, Vector3(0, -0.05, 0.4), Vector3(0.7, 0.7, 1.4)], [n, Vector3(0, 1.3, -0.5), Vector3(2.4, 1.5, 0.12)], [n, Vector3(-0.95, 0.65, 0), Vector3(0.25, 1.3, 1.3)], [n, Vector3(0.95, 0.65, 0), Vector3(0.25, 1.3, 1.3)], [n, Vector3(0, 0.35, 2.0), Vector3(0.35, 0.3, 3.4)]]:
			var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = b[2]; mi.mesh = x; mi.material_override = iron; mi.position = b[1]; b[0].add_child(mi)
	for b in plan.artillery.size() / 4: _bats.append({"cool": rng.randf_range(4.0, SALVO_EVERY), "x": (plan.artillery[b * 4].x + plan.artillery[b * 4 + 3].x) * 0.5, "first": b * 4})
	men = Garrison.new(); if belt > 0.0: men.belt = belt
	men.setup(self, land, plan); men.idle = idle; men.fear = fear; men.nervy = nervy
	_bear = _multi(Shapes.guard(), men.hands.size() * 2, "res://shaders/guard.gdshader"); _load = _boxes(Vector3(0.62, 0.42, 0.40), Color(0.22, 0.24, 0.13), men.hands.size()); _poles = _boxes(Vector3(0.62, 0.05, 2.0), Color(0.42, 0.40, 0.33), men.hands.size())
	for y in plan.bays:
		if y.kind == "ammo": var t := (y.b - y.a).normalized(); for a in 12: var q := y.mid + t * (a % 6 - 2.5) * 1.25 + y.out * 1.35; _heaps.append(Transform3D(Basis(Vector3.UP, -t.angle()), Vector3(q.x, land.ground(y.mid.x, y.mid.y) + 0.4 + a / 6 * 0.75, q.y)))
	_heap = _boxes(Vector3(1.1, 0.75, 0.8), Color(0.22, 0.24, 0.13), _heaps.size() + plan.guns.size() * 2)
	looks = Looks.new(); add_child(looks); looks.setup(self)
	for q in LEADERS:
		var b := Shapes.synapse(0); add_child(b); (b.get_child(1) as OmniLight3D).light_energy = 0.0
		((b.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.08
		var w := {"q": q, "home": -330.0 + 220.0 * q, "body": b, "wait": 0.0, "fall": 0.0}; _arrive(w); w.pos.y = -420.0; leaders.append(w)
	_draw_men()

func _multi(mesh: Mesh, count: int, shader: String) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 330, 1700))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var m := Shapes.mat(shader); mi.material_override = m; _mats.append(m); add_child(mi); return mm

func _boxes(size: Vector3, col: Color, count: int) -> MultiMesh:
	var b := BoxMesh.new(); b.size = size; var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.9; b.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = b; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 330, 1700))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi); return mm

func _draw_hands() -> void:
	var away := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -80, 0))
	for n in men.hands.size():
		var h := men.hands[n]; var show := h.man >= 0; var i := maxi(h.man, 0); var b := Basis(Vector3.UP, men.yaw[i]); var p := men.pos[i]; var go := float(men.state[i] == Garrison.GO and men.wait[i] <= 0.0)
		_load.set_instance_transform(n, Transform3D(b, p + b * Vector3(0, 1.28, 0.42)) if show and not h.bearer and h.full else away)
		var q := p + b * Vector3(0, 0, 2.3); q.y = land.ground(q.x, q.z); var up := (p - q).normalized(); var tilt := Basis(b.x, up.cross(b.x).normalized() * -1.0, -up) if show else Basis()
		_bear.set_instance_transform(n * 2, Transform3D(b, q) if show and h.bearer else away); _bear.set_instance_custom_data(n * 2, Color(fposmod(n * 0.41, 1.0), go, 0, 0))
		var mid := (p + q) * 0.5 + Vector3(0, 0.82, 0)
		_poles.set_instance_transform(n, Transform3D(tilt, mid) if show and h.bearer else away)
		_bear.set_instance_transform(n * 2 + 1, Transform3D(tilt * Basis(Vector3.RIGHT, -PI * 0.5), mid + tilt * Vector3(0, 0.18, 0.9)) if show and h.bearer and h.full else away); _bear.set_instance_custom_data(n * 2 + 1, Color(0.3, 0, 0, 0))

func _draw_heaps() -> void:
	var away := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -80, 0))
	for n in _heaps.size(): _heap.set_instance_transform(n, _heaps[n] if men.stock[n / 12] * 12.0 / Garrison.STOCK > n % 12 else away)
	for g in plan.guns.size():
		var u := plan.guns[g]; var b := Basis(Vector3.UP, -u.yaw)
		for a in 2:
			var p := u.pos + b * Vector3(0.95 + a * 0.55, 0, 0.9); p.y = land.ground(p.x, p.z) + 0.2
			_heap.set_instance_transform(_heaps.size() + g * 2 + a, Transform3D(b.scaled(Vector3(0.42, 0.5, 0.75)), p) if men.ammo[g] > a * men.belt * 0.5 and men.carry[g] <= 0.0 else away)

func _draw_men() -> void:
	_draw_hands(); if Engine.get_process_frames() % 15 == 0: _draw_heaps()
	for i in Garrison.MAX:
		if men.state[i] == Garrison.DOWN:
			_men.set_instance_transform(i, Transform3D(Basis(Vector3.UP, men.yaw[i]) * Basis(Vector3.RIGHT, PI * 0.5), men.pos[i] + Vector3(0, 0.25, 0))); _men.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 0, 0, 0.25)); continue
		if men.state[i] == Garrison.NONE or men.state[i] == Garrison.CARRIED: _men.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -80, 0))); continue
		_men.set_instance_transform(i, Transform3D(Basis(Vector3.UP, men.yaw[i]), men.pos[i])); _men.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), float(men.state[i] == Garrison.GO and men.wait[i] <= 0.0), 0, 0))
	for g in _guns.size(): _guns[g].rotation = Vector3(0, -men.gun_yaw[g], 0) if men.crewed[g] else Vector3(-0.5, -men.gun_yaw[g], 0.25)
	for f in plan.forts: for g in f.guns:          # these can be somewhere else, or on a man's shoulder
		if men.carry[g] <= 0.0: _guns[g].position = plan.guns[g].pos; continue
		for o: int in men.fposts[plan.guns[g].fort]: if men.posts[o].gun == g: _guns[g].position = men.posts[o].at + Vector3(0, 1.55, 0); if men.posts[o].man >= 0: _guns[g].rotation = Vector3(0.1, men.yaw[men.posts[o].man], 0)
	for b in _bars.size():
		_bars[b].visible = b < men.blocks.size()
		if _bars[b].visible: var k: Array = men.blocks[b]; var ln := plan.lines[k[0]]; var h := men.nearest(k[0], Vector2(k[1], plan.z_at(k[0], k[1]))); _bars[b].position = plan.at(ln[h], 0.7)

func corpse(p: Vector3) -> void:
	var s := rng.randf(); _dead.set_instance_transform(_di, Transform3D(Basis(Vector3.UP, s * TAU) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(p.x, land.ground(p.x, p.z) + 0.25, p.z))); _dead.set_instance_custom_data(_di, Color(s, 0, 0, 1)); _di = (_di + 1) % 1200

func tell(what: String, k: int, l: int) -> void:
	if l < 0: _say("Strongpoint %d " % (k + 1) + {"cut off": "is cut off", "reached": "can be reached again", "lost": "has fallen", "manned": "is manned again"}[what]); return
	var line: String = ["front", "second", "third", "fourth", "last"][l] + " line"; var s := "Sector %d " % (k + 1)
	if l == Garrison.LAST: line = "strongpoint %d" % (Garrison.fort_of(k) + 1) + (" has fallen" if what == "broken" else "")
	_say(s + {"back": "falls back to the %s", "forward": "goes forward to retake the %s", "taken": "has retaken the %s", "failed": "fails to retake the %s", "broken": "is gone: %s"}[what] % line)
func tell_ammo(what: String, k: int) -> void:
	_say("Sector %d: a machine gun is out of ammunition" % (k + 1) if what == "gun" else "Sector %d: the ammunition dump is lost" % (k + 1) if what == "dump" else "Strongpoint %d is out of ammunition" % (k + 1))
var _told := {}
func tell_nerve(what: String, k: int) -> void:
	if clock - _told.get(what + str(k), -99.0) < 12.0: return
	_told[what + str(k)] = clock; _say("Sector %d: " % (k + 1) + ("a squad breaks and runs" if what == "ran" else "a squad has rallied"))
func tell_crew(what: String, n: int, c: Garrison.Crew) -> void:
	_say(("Battery %d: a gun crew is dead" % ((n - plan.mortars.size()) / 4 + 1) if c.field else "Sector %d: a mortar crew is dead" % (c.sec + 1)) if what == "dead" else "Sector %d: a mortar crew leaves its pit" % (c.sec + 1))
func _say(s: String) -> void:
	news.append("%d:%02d  " % [int(clock) / 60, int(clock) % 60] + s)
	if news.size() > 6: news.pop_front()

func fire(o: Vector3, d: Vector3, far: float, punch: float) -> void:
	horde.rays.append(Vector4(o.x, o.y, o.z, far)); horde.rays.append(Vector4(d.x, d.y, d.z, punch)); horde.shots.append([o, d, far, punch])

func _landed(sent: Array, dist: Array) -> void:
	for i in sent.size():
		var o: Vector3 = sent[i][0]; var d: Vector3 = sent[i][1]; var heavy: bool = sent[i][3] > 0.0; var end: float = dist[i] if dist[i] >= 0.0 else sent[i][2]
		if heavy: end = minf(end + 3.0, sent[i][2])
		for w in leaders:
			if not w.alive: continue
			var e: Vector3 = w.body.position + Vector3(0, 1.8, 0) - o; var t := e.dot(d)
			if t > 0.0 and t < end + 1.0 and (e - d * t).length() < 1.6: _hurt(w, 1.0 if heavy else 0.25)
		_tr.set_instance_transform(_ti, Transform3D(Basis(d * end, Vector3.UP, Vector3.BACK), o)); _tr.set_instance_custom_data(_ti, Color(clock, maxf(end / 260.0, 0.03), 1.0 if heavy else 0.0, 0)); _ti = (_ti + 1) % 1500

func shell(p: Vector3, r: float, delay: float, heavy: bool) -> void: _shells.append([clock + delay, p, r, heavy])

func _explode(p: Vector3, r: float, heavy: bool) -> void:
	p.y = land.ground(p.x, p.z); horde.blasts.append(Vector4(p.x, p.y, p.z, r))
	_bl.set_instance_transform(_bi, Transform3D(Basis(), p)); _bl.set_instance_custom_data(_bi, Color(clock, r * 2.1, rng.randf(), rng.randf_range(2.5, 4.0))); _bi = (_bi + 1) % 160
	var best := _light[0]
	for l in _light: if l.light_energy < best.light_energy: best = l
	best.position = p + Vector3(0, 4, 0); best.light_energy = 12.0
	for w in leaders: if w.alive and Vector2(w.pos.x - p.x, w.pos.y - p.z).length() < r + 1.0: _hurt(w, 999.0 if heavy else 20.0)

# --- the mortars: quick and exact on ground worked out beforehand; anywhere else somebody has to see it, and the first shells fall wide

func _safe(x: float, z: float) -> bool:      # no shells on a trench our men are in, or are on their way to
	var k := Garrison.sec_of(x); var h := men.held[k]
	if men.push[k] >= 0.0: h -= 1
	for n in plan.forts.size(): if men.gone[n] == 0 and Vector2(x, z).distance_to(plan.forts[n].c) < 28.0: return false
	return z < plan.z_at(mini(h, Garrison.LAST), clampf(x, -439, 439)) - (14.0 if h < Garrison.LAST else 32.0)

func _mortars(dt: float) -> void:
	for q in _tubes.size():
		var t: Dictionary = _tubes[q]; t.cool -= dt; if t.cool > 0.0: continue
		var hands := men.serving(q); if hands == 0: t.cool = 1.0; t.cell = -1; continue
		t.cool = 2.0 / hands * TUBE_EVERY * rng.randf_range(0.8, 1.2); var best := 7.0; var cell := -1
		for n in 26:                            # what the men report: crowds in the open, or in a trench they have lost
			var x := clampf(t.pos.x + rng.randf_range(-230, 230), -436, 436); var k := Garrison.sec_of(x); var z := plan.z_at(mini(men.held[k], Garrison.LAST), x) - rng.randf_range(15, 150)
			if not _safe(x, z): continue
			var c := int((z + 500) / 8) * Horde.CW + int((x + 450) / 8); var v: float = horde.coarse[c] * (1.6 if c == t.cell else 1.0)
			if v > best: best = v; cell = c
		if cell >= 0:
			t.miss = maxf(t.miss * 0.45, 1.5) if cell == t.cell else 11.0
			t.cell = cell; var a := rng.randf() * TAU; shell(Vector3(cell % Horde.CW * 8.0 - 446.0 + cos(a) * t.miss, 0, cell / Horde.CW * 8.0 - 496.0 + sin(a) * t.miss), SHELL_R, 1.6, false); continue
		t.cell = -1; var near: Array[Vector3] = []
		for m in plan.marks: if absf(m.x - t.pos.x) < 230.0 and _safe(m.x, m.z): near.append(m)
		if near.size(): var m: Vector3 = near[rng.randi() % near.size()]; shell(m + Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7)), SHELL_R, 1.2, false)

# --- the field guns: whole salvoes on the thickest crowd anyone can see; when there is none, on woods and gullies where the maps say a swarm could gather

func _batteries(dt: float) -> void:
	for t in _field: t.position.z = move_toward(t.position.z, 0.0, 1.2 * dt)
	for k in range(_cues.size() - 1, -1, -1):
		if clock < _cues[k][0]: continue
		var t: Node3D = _field[_cues[k][1]]; _cues.remove_at(k); t.position.z = 0.9; var at := t.global_transform * Vector3(0, 0, -5.0)
		_bl.set_instance_transform(_bi, Transform3D(Basis(), at)); _bl.set_instance_custom_data(_bi, Color(clock, 5.0, rng.randf(), 1.2)); _bi = (_bi + 1) % 160
	for b in _bats:
		b.cool -= dt; if b.cool > 0.0: continue
		var ready := []; for g in 4: if rng.randf() * 3.0 < men.serving(plan.mortars.size() + b.first + g): ready.append(g)      # with fewer hands a gun misses some of the salvoes
		if ready.is_empty(): b.cool = 2.0; continue
		b.cool = SALVO_EVERY * rng.randf_range(0.85, 1.15); var best := 40.0; var at := Vector2.INF; var seen := true
		for n in 40:
			var x := clampf(b.x + rng.randf_range(-260, 260), -432, 432); var z := hold_z(x) - rng.randf_range(35, 210); var v := 0.0; var c := int((z + 500) / 8) * Horde.CW + int((x + 450) / 8)
			for j in range(-1, 2): for i in range(-1, 2): v += horde.coarse[clampi(c + j * Horde.CW + i, 0, Horde.CW * Horde.CH - 1)]
			if v > best: best = v; at = Vector2(x, z + 8.0)      # they will have come on a little by the time it lands
		if at == Vector2.INF:
			seen = false; best = 0.0
			for n in 30:
				var x := clampf(b.x + rng.randf_range(-200, 200), -425, 425); var z := maxf(hold_z(x) - rng.randf_range(130, 240), -470.0); var g := land.ground(x, z)
				var low := (land.ground(x - 14, z) + land.ground(x + 14, z) + land.ground(x, z - 14) + land.ground(x, z + 14)) * 0.25 - g + (3.0 if land.in_wood(x, z) else 0.0)
				if low > best: best = low; at = Vector2(x, z)
			if at == Vector2.INF: continue
		fired[int(not seen)] += 1
		for g: int in ready:
			var p := at + Vector2((g - 1.5) * 13.0 + rng.randf_range(-6, 6), rng.randf_range(-9, 9)); var wait := g * 0.25 + rng.randf() * 0.15; _cues.append([clock + wait, b.first + g])
			if _safe(p.x, p.y + 10.0): shell(Vector3(p.x, 0, p.y), FIELD_R, FLIGHT + wait, false)

# --- the Warriors: each walks up through ground the guns cannot see, waits in cover with its own bugs, sends them over together

func _arrive(w: Dictionary) -> void:
	w.merge({"alive": true, "hp": HP, "pos": Vector2(w.home + rng.randf_range(-40, 40), -466.0), "path": PackedVector2Array(), "plan": 0.5, "rush": 0.0, "since": 0.0, "forward": false, "line": -9, "aim": Vector4()}, true); w.body.rotation = Vector3.ZERO

func _hurt(w: Dictionary, d: float) -> void:
	w.hp -= d
	if w.hp <= 0.0 and w.alive: w.alive = false; w.wait = RETURN; w.fall = 0.0

func hold_z(x: float) -> float: var h := men.held[Garrison.sec_of(x)]; return plan.z_at(h, x) if h < Garrison.LINES else plan.z_at(Garrison.LAST, x) + 60.0

func _walk(w: Dictionary, dt: float) -> void:
	w.plan -= dt; var h := men.held[Garrison.sec_of(w.pos.x)]
	if h != w.line and w.rush <= 0.0: w.plan = minf(w.plan, 1.0); w.line = h
	if w.plan <= 0.0 and not horde.vis.is_empty():
		w.plan = 45.0; var goal := Vector2(w.home, hold_z(w.home) - 45.0); var best := -1e9
		for x in range(int(w.home) - 70, int(w.home) + 71, 4):          # deep cover 40..190 m from the men
			for d in range(40, 191, 6):
				var z := hold_z(x) - d; var c := land.cell_of(Vector2(x, z)); var hid := 0
				for b in range(-2, 3): for a in range(-2, 3): hid += int(horde.vis[(c.y + b) * Field.GW + c.x + a] == 0)
				var v := hid * 3.0 - absf(x - w.pos.x) * 0.08 - d * 0.05 - (0.0 if horde.vis[c.y * Field.GW + c.x] == 0 else 60.0)
				if v > best: best = v; goal = Vector2(x, z)
		var c0 := land.cell_of(Vector2(minf(w.pos.x, w.home) - 80, minf(w.pos.y, goal.y) - 6)); var c1 := land.cell_of(Vector2(maxf(w.pos.x, w.home) + 80, maxf(w.pos.y, goal.y) + 6))
		for j in range(c0.y, c1.y + 1): for i in range(c0.x, c1.x + 1): var m := horde.vis[j * Field.GW + i]; land.nav.set_point_weight_scale(Vector2i(i, j), 1.0 + (0.0 if m == 0 else 12.0 * _bits(m)))
		w.path = land.route_quiet(w.pos, goal)
	if not w.path.is_empty():
		w.forward = false; var to: Vector2 = w.path[0] - w.pos
		if to.length() < 1.0: w.path = w.path.slice(1)
		else: w.pos += to.normalized() * SPEED * dt; w.body.rotation.y = lerp_angle(w.body.rotation.y, atan2(to.x, to.y), 1.0 - exp(-6.0 * dt))
	else: w.forward = true; w.body.rotation.y = lerp_angle(w.body.rotation.y, 0.0, 1.0 - exp(-3.0 * dt))
	w.since += dt; w.rush -= dt; var waiting := horde.waiting(w.q)
	if w.rush <= 0.0 and w.forward and w.since > 3.0 and (waiting > enough or (w.since > PATIENCE and waiting > enough * 0.4)): w.rush = RUSH; w.since = -RUSH * 0.6; rushes += 1; w.aim = _aim(w, waiting); went[int(w.aim.z)] += 1

## Against the strongpoints it has a choice: enough bugs, and it storms the one ahead; else past it, on the side fewer guns can hit.
func _aim(w: Dictionary, waiting: int) -> Vector4:
	var k := Garrison.sec_of(w.pos.x); if men.held[k] != Garrison.LAST: return Vector4()
	var n := Garrison.fort_of(k); var f := plan.forts[n]
	if waiting > STORM * men.men_of(Garrison.LAST, k).size(): return Vector4(f.c.x, f.c.y, 1, 0)
	var best := Vector4(); var least := 1e9
	for g: int in [n - 2, n]:
		if g < 0 or g > plan.forts.size() - 3: continue
		var a := plan.forts[g].c; var b := plan.forts[g + 2].c; var x := (a.x + b.x) * 0.5; var fire_ := 0.0
		for j in range(-6, 5): for i in range(-2, 3): fire_ += _bits(horde.vis[land.cell_of(Vector2(x + i * 6.0, plan.z_at(Garrison.LAST, x) + j * 8.0)).y * Field.GW + land.cell_of(Vector2(x + i * 6.0, 0)).x] & 127)
		fire_ += absf(x - w.pos.x) * 0.3; if fire_ < least: least = fire_; best = Vector4(x, 0, 2, clampf((b.x - a.x) * 0.5 - 34.0, 8.0, 40.0))
	return best

func _bits(m: int) -> int:
	return (m & 127) + ((m >> 30) & 1) + ((m >> 31) & 1)

func step(dt: float) -> void:
	clock += dt; steps += 1
	for m in _mats: m.set_shader_parameter("t", clock)
	for l in _light: l.light_energy *= exp(-7.0 * dt)
	men.step(dt); _mortars(dt); _batteries(dt)
	for k in range(_shells.size() - 1, -1, -1):
		if clock >= _shells[k][0]: _explode(_shells[k][1], _shells[k][2], _shells[k][3]); _shells.remove_at(k)
	for w in leaders:
		var g := land.ground(w.pos.x, w.pos.y); horde.nodes[w.q] = Vector4(); horde.going[w.q] = 0.0; horde.want[w.q] = w.aim if w.rush > 0.0 else Vector4()
		if w.alive:
			_walk(w, dt); w.body.position = Vector3(w.pos.x, g, w.pos.y)
			horde.nodes[w.q] = Vector4(w.pos.x, w.pos.y, RANGE, 1); if w.rush > 0.0: horde.going[w.q] = RUSH - w.rush + 0.01
		else:
			w.fall += dt; w.wait -= dt; w.body.rotation.x = -minf(w.fall * 3.0, 1.5); w.body.position.y = g + 0.6
			if w.wait <= 0.0: _arrive(w)
	_look -= dt; if _look <= 0.0: _look = 1.5; horde.guns_changed = true      # what the men can see changes as they come and go
	horde.spawn_p = clampf(inflow * dt / maxf(horde.ready_(), 1.0), 0.0, 1.0) if clock > 0.3 else 0.0
	horde.step(dt)
	if not over: over = men.held.count(Garrison.LINES) == Garrison.SECS; if over: news.append("The front is gone")

func _process(delta: float) -> void:
	if not paused: for i in int(rate): step(minf(delta, 1.0 / 30.0) if fixed <= 0.0 else fixed)
	_draw_men()

## Where the worst of it is right now.
func hottest() -> Vector3:
	var best := -1.0; var at := Vector3.ZERO
	for k in Garrison.SECS:
		var h := mini(men.held[k], Garrison.LAST); var v: float = men.bugs[h][k] + (120.0 if men.push[k] >= 0.0 else 0.0) + (150.0 if clock - men.fell[k] < 15.0 else 0.0) + (150.0 if men.fled.any(func(e: Array) -> bool: return e[2] == k and clock - e[0] < 12.0) else 0.0); var x := Garrison.mid(k)
		if v > best: best = v; at = Vector3(x, 0, plan.z_at(h, x) - 6.0)
	return at
