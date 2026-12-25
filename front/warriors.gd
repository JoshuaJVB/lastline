class_name Warriors extends Node3D
## How the Warriors that lead the bugs are drawn (art/warrior.py, shaders/warrior.gdshader). Reads the battle, never changes it.
const KINDS := ["blades", "gun", "claws"]
const FAR := 90.0
const STRIDE := 3.6          # m, as in the shader
var b: Battle
var _all: Array[Dictionary] = []
static var _mats := {}

static func mat(n: String) -> ShaderMaterial:
	if not _mats.has(n): var m := ShaderMaterial.new(); m.shader = load("res://shaders/warrior.gdshader"); m.set_shader_parameter("skin", Art._tex(n + "_c")); m.set_shader_parameter("dirs", Art._tex(n + "_n")); _mats[n] = m
	return _mats[n]

## One of them: near and far version, driven by act = (steps, walks, rears up, dead).
static func one(kind: String, seed_: float) -> Node3D:
	var n := Node3D.new()
	for s: String in ["near", "far"]:
		var mi := MeshInstance3D.new(); mi.mesh = Art.mesh("warrior_%s_%s" % [kind, s]); mi.material_override = mat("warrior_%s_%s" % [kind, s]); mi.custom_aabb = AABB(Vector3(-3, -1, -4.5), Vector3(6, 5.5, 8)); mi.set_instance_shader_parameter("seed", seed_)
		if s == "near": mi.visibility_range_end = FAR
		else: mi.visibility_range_begin = FAR
		n.add_child(mi)
	return n
static func act(n: Node3D, v: Vector4) -> void: for c in n.get_children(): c.set_instance_shader_parameter("act", v)
static func time(t: float) -> void: for m: ShaderMaterial in _mats.values(): m.set_shader_parameter("t", t)

func setup(battle: Battle, only := "") -> void:      # only: show them all as this kind
	b = battle
	for s in b.hive.beasts:
		var n := one(only if only != "" else Overmind.KINDS[s.kind], fposmod(s.n * 0.618 + 0.2, 1.0)); add_child(n)
		_all.append({"w": s, "n": n, "was": s.pos, "steps": 0.0, "go": 0.0, "up": 0.0, "rush": false, "roar": -9.0, "tilt": Basis()})

func step(dt: float) -> void:
	if b == null: return      # the old ones are shown
	time(b.clock)
	for a in _all:
		var w: Overmind.Beast = a.w; var n: Node3D = a.n; var gone: float = w.pos.distance_to(a.was); a.was = w.pos
		if gone < 3.0 and dt > 0.0: a.steps += gone / STRIDE; a.go = move_toward(a.go, clampf(gone / dt / 3.0, 0.0, 1.0), dt * 3.0)
		if w.charge and not a.rush: a.roar = b.clock      # goes in: rears up first
		a.rush = w.charge; var since: float = b.clock - a.roar; a.up = move_toward(a.up, float((since < 1.6 or b.clock - w.struck < 0.28) and w.alive), dt * (4.5 if since > 1.6 else 2.2))      # and with every blow
		var e := 1.0; var g := b.land.ground(w.pos.x, w.pos.y); if dt <= 0.0 and a.has("set"): continue
		a["set"] = true; var dead := 0.0 if w.alive else clampf(w.fall / 0.9, 0.0, 1.0); var d := e * 0.6; var p := Vector3(w.pos.x, g, w.pos.y); var y := Basis(Vector3.UP, w.yaw)
		var lie := smoothstep(0.35, 1.0, dead)      # knees first, then over on his side
		if w.alive: n.transform = Transform3D(y, p)
		else:
			var up := Vector3(b.land.ground(p.x - d, p.z) - b.land.ground(p.x + d, p.z), 2.0 * d, b.land.ground(p.x, p.z - d) - b.land.ground(p.x, p.z + d)).normalized(); var lay := Basis(Quaternion(Vector3.UP, up)) if up.dot(Vector3.UP) < 0.9999 else Basis()
			n.transform = Transform3D(Basis().slerp(lay, lie) * y * Basis(Vector3.BACK, 1.42 * lie), p + up * 0.42 * lie)
		act(n, Vector4(a.steps, a.go, smoothstep(0.0, 1.0, a.up), dead))
