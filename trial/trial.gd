class_name Trial extends Node3D
## The test field: one 100 m stretch of trench against one group of Warriors, their bugs and two carnifexes. Apart from the battle for the front, by its rules.

const LAS := {"Left": Vector2(-44, -180), "Right": Vector2(44, -180), "Far back": Vector2(0, -118), "None": Vector2.INF}
static var las_at := "Left"
static var led := true
static var round_ := 7
const TALL := [3.4, 3.4, 3.4, 4.2]
const HP := [280.0, 260.0, 380.0, 4480.0]      # rounds of a machine gun; a rifle shot counts a quarter. A carnifex: 16 Warriors, tabletop (290 heavy stubber hits to 18)
const TOP := 6.4                 # m/s a carnifex gets to, in about 6 s. Ours
const PUSH := 1.1                # m/s2
const CARNIFEXES := 2

class Body:
	var n: int; var kind: int; var slot := 0; var pos := Vector2.ZERO; var y := 0.0; var yaw := 0.0; var hp := 0.0; var began := 0.0; var alive := true; var fall := 0.0; var speed := 0.0; var goal := -1; var waits := true; var cool := 0.0; var struck := -9.0; var steps := 0.0; var hits := [0, 0, 0]; var died := 0.0; var trod := 0; var node: Node3D; var up := 0.0; var prey: Watch.Man; var look := 0.0

var land: TrialLand
var watch: Watch
var horde: Horde
var mind: Mind
var bodies: Array[Body] = []
var inflow := 200.0              # bugs a second. The front has 1880 on 832 m, that would be 225 here
var clock := 0.0
var steps := 0
var fixed := 0.0
var rate := 1
var talk := false
var paused := false
var ended := -1.0
var show_: TrialShow
var cam: FlyCam
var kills := PackedInt32Array()  # shots that hit a bug, per threat
var _look := 0.0

func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, true); cam = FlyCam.new(); cam.ground = _flat; cam.trench_z = _flat.bind(0.0); add_child(cam); cam.make_current(); cam.set_process(false)
	las_at = arg("las", las_at); led = arg("led", str(int(led))) == "1"; round_ = int(arg("seed", str(round_))); inflow = float(arg("inflow", str(inflow))); fixed = float(arg("fixed", "0")); rate = int(arg("rate", "1")); talk = arg("talk", "") != ""
	land = TrialLand.new(); add_child(land); land.make(1); land.show_ground(); kills.resize(9)
	horde = Horde.new(); horde.n = 40000; horde.wide = TrialLand.HALF; horde.gants = 0.25; add_child(horde); horde.setup(land); horde.prefill = 0.0; horde.on_shots = _landed; horde._frame = round_ * 100003 % 1000000007
	var at: Vector2 = LAS.get(las_at, Vector2.INF); if las_at.contains(","): at = Vector2(float(las_at.split(",")[0]), float(las_at.split(",")[1]))
	watch = Watch.new(); watch.setup(self, round_, at)
	for i in 3: _body(i, Vector2(-3 + 3 * i, -440), i)
	for i in CARNIFEXES: _body(3, Vector2(-8 + 16 * i, -455), i)
	if not led: for b in bodies: if b.kind < 3: b.alive = false; b.fall = 99.0
	mind = Mind.new(); mind.setup(self, round_); if talk: mind.table()
	show_ = TrialShow.new(); add_child(show_); show_.start(self)
	cam.ground = land.ground; cam.far_out = 330.0; cam.rear = -60.0; cam.set_tactical(true); cam.focus = Vector3(0, 0, -235); cam.dist = 165.0; cam._place(1.0); cam.set_process(true)
	var t := arg("test", ""); if t != "": add_child((load("res://tests/%s.gd" % t) as GDScript).new())

func _flat(_x: float, _z: float) -> float: return 0.0
func _body(kind: int, at: Vector2, slot: int) -> void:
	var b := Body.new(); b.n = bodies.size(); b.kind = kind; b.pos = at; b.slot = slot; b.hp = HP[kind]; b.y = land.ground(at.x, at.y); bodies.append(b)
func leaders() -> int: return bodies.filter(func(b: Body) -> bool: return b.kind < 3 and b.alive).size()
func middle() -> Vector2:
	var p := Vector2.ZERO; for b in bodies: if b.kind < 3 and b.alive: p += b.pos
	return p / maxi(leaders(), 1)
func ready_beasts() -> Array: return bodies.filter(func(b: Body) -> bool: return b.kind == 3 and b.alive and b.waits and b.pos.distance_to(mind.pos) < Mind.REACH)
## The carnifex that is at this target; without one named, the healthiest that is waiting.
func beast(on := -1) -> Body:
	var best: Body
	for b in bodies: if b.kind == 3 and b.alive and (b.goal == on if on >= 0 else b.waits and b.pos.distance_to(mind.pos) < Mind.REACH) and (best == null or b.hp > best.hp): best = b
	return best

func fire(o: Vector3, d: Vector3, far: float, punch: float, by: int) -> void:
	horde.rays.append(Vector4(o.x, o.y, o.z, far)); horde.rays.append(Vector4(d.x, d.y, d.z, punch)); horde.shots.append([o, d, far, punch, by])

func _landed(sent: Array, dist: Array, who: Array, at: Array) -> void:
	for i in sent.size():
		var s: Array = sent[i]; var punch: float = s[3]; var end: float = dist[i] if dist[i] >= 0.0 else s[2]; if punch > 0.0: end = minf(end + (punch if punch > 9.0 else 3.0), s[2])
		var by: int = s[4]; if dist[i] >= 0.0: kills[by] += 1
		if who[i] >= 0 and (dist[i] < 0.0 or at[i] <= dist[i] + (punch if punch > 9.0 else 3.0 if punch > 0.0 else 0.3)):
			end = minf(end, at[i]); wound(bodies[who[i]], Watch.LAS_HITS if by == 8 else 1.0 if punch > 0.0 else 0.25, 2 if by == 8 else 0 if punch > 0.0 else 1); if by == 8: watch.las_hits += 1
			mind.struck(by, s[0] + s[1] * end)
		elif dist[i] >= 0.0 or by == 8: mind.struck(by, s[0] + s[1] * end)
		show_.shot(s[0], s[1] * end, by == 8, punch > 0.0)

func wound(b: Body, d: float, by: int) -> void:
	if not b.alive: return
	b.hp -= d; b.hits[by] += 1; if b.hp <= 0.0: b.alive = false; b.died = clock; b.fall = 0.0; b.speed = 0.0
func corpse(p: Vector3) -> void: if show_: show_.corpse(p)

func step(dt: float) -> void:
	clock += dt; steps += 1; watch.step(dt); mind.step(dt)
	for b in bodies: if b.alive: (_carnifex if b.kind == 3 else _warrior).call(b, dt); b.y = land.ground(b.pos.x, b.pos.y)
	for b in bodies: if not b.alive: b.fall += dt
	for b in bodies: horde.bigs[b.n] = Vector4(b.pos.x, b.y, b.pos.y, (TALL[b.kind] if b.kind == 3 or b.speed > 6.0 else Overmind.STOOPED)) if b.alive else Vector4()
	_look -= dt; if _look <= 0.0: _look = 1.5; horde.guns_changed = true
	horde.spawn_p = clampf(inflow * dt / float(horde.ready_() if horde.ready_() > 0 else horde.n), 0.0, 1.0) if clock > 0.3 else 0.0; horde.step(dt)
	if ended < 0.0 and watch.alive() == 0: ended = clock

func _process(delta: float) -> void:
	if not paused: for i in rate: step(minf(delta, 1.0 / 30.0) if fixed <= 0.0 else fixed)
	show_.draw()

## They lead: stay together in the low ground, and go into the trench only when nothing there can shoot any more.
func _warrior(b: Body, dt: float) -> void:
	var to := mind.pos + Vector2([0.0, -2.9, 2.9][b.slot], [1.8, -1.2, -1.2][b.slot]) - b.pos; b.cool -= dt; b.look -= dt
	if b.look <= 0.0: b.look = 0.3; b.prey = _closest(b.pos, 6.0)
	if b.prey and b.prey.hp > 0.0: to = Vector2(b.prey.pos.x, b.prey.pos.z) - b.pos; if to.length() < 3.0 and b.cool <= 0.0: b.cool = 0.9; b.struck = clock; watch.hurt(b.prey, 6.0, "warrior")
	b.speed = 0.0; if to.length() < 0.6: return
	b.speed = minf(to.length() * 2.0, 6.7); b.pos += to.normalized() * b.speed * dt; b.yaw = lerp_angle(b.yaw, atan2(to.x, to.y), 1.0 - exp(-6.0 * dt)); b.steps += b.speed * dt / Warriors.STRIDE

func _closest(p: Vector2, far: float) -> Watch.Man:
	var best: Watch.Man; for m in watch.men: if m.hp > 0.0: var d := Vector2(m.pos.x, m.pos.z).distance_to(p); if d < far: far = d; best = m
	return best

## A battering ram: slow to start, hard to turn, runs over whoever is in the way and does not stop for them. With nobody to tell it where, at whatever is closest.
func _carnifex(b: Body, dt: float) -> void:
	var told := leaders() > 0; b.cool -= dt; b.look -= dt
	if not told and b.waits: b.waits = false; b.goal = -1
	var to := Vector2.ZERO; var hold := false
	if b.waits:
		to = mind.pos + Vector2(-8.0 + 16.0 * b.slot, -5.0) - b.pos; hold = to.length() < 2.5
	else:
		if b.goal >= 0 and watch.threats[b.goal].men == 0: b.goal = -1; b.look = 0.0
		if b.look <= 0.0 or (b.prey and b.prey.hp <= 0.0): b.look = 0.4; b.prey = _closest(b.pos, 600.0 if not told or mind.all_out() else 26.0)
		if b.goal >= 0:
			var g := watch.threats[b.goal].pos; to = Vector2(g.x, g.z) - b.pos
			if to.length() < 5.0 and b.prey: to = Vector2(b.prey.pos.x, b.prey.pos.z) - b.pos
		elif b.prey and b.prey.hp > 0.0: to = Vector2(b.prey.pos.x, b.prey.pos.z) - b.pos
		elif told: b.waits = true; return
		else: hold = true
	var close := not b.waits and to.length() < 3.0; if land.mask[int(b.pos.y + 500.0) * Field.W + int(b.pos.x + 450.0)] > 0.5: b.speed = minf(b.speed, 2.4)      # a trench is narrow for it
	var top := 0.0 if hold else Mind.PACE if b.waits else 1.0 if close else TOP
	b.speed = move_toward(b.speed, top, (PUSH if top > b.speed else 3.5) * dt)
	if to.length() > 0.3: var w := atan2(to.x, to.y); b.yaw = rotate_toward(b.yaw, w, (1.6 - 0.15 * b.speed) * dt); if absf(wrapf(w - b.yaw, -PI, PI)) > 1.0: b.speed = minf(b.speed, 2.5)
	b.pos += Vector2(sin(b.yaw), cos(b.yaw)) * b.speed * dt; b.pos.x = clampf(b.pos.x, -58.0, 58.0); b.steps += b.speed * dt / 4.4
	for o in bodies: if o != b and o.alive: var e := b.pos - o.pos; var l := e.length(); if l < 4.0 and l > 0.01: b.pos += e / l * minf(4.0 - l, 2.0 * dt)
	if b.waits: return
	watch.smash(b.pos + Vector2(sin(b.yaw), cos(b.yaw)) * 1.5, 2.6); var ahead := b.pos + Vector2(sin(b.yaw), cos(b.yaw)) * 1.6
	if b.speed > 3.1:
		for m in watch.men: if m.hp > 0.0 and Vector2(m.pos.x, m.pos.z).distance_to(ahead) < 2.1: if watch.hurt(m, 99.0, "trampled"): b.trod += 1
	if b.cool <= 0.0 and b.prey and b.prey.hp > 0.0 and Vector2(b.prey.pos.x, b.prey.pos.z).distance_to(b.pos) < 4.0:
		b.cool = 2.2; b.struck = clock; var n := 0
		for m in watch.men: if m.hp > 0.0 and n < 1 and Vector2(m.pos.x, m.pos.z).distance_to(ahead) < 3.2: n += 1; if watch.hurt(m, 99.0, "carnifex"): b.trod += 1
