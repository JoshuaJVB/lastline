class_name Trench extends RefCounted
## One side of the test: 45 men, 3 machine guns, 2 mortars, the same rules left and right. Every shot is a real ray.
## All numbers are ours: first guesses.

const MEN := 45
const GUNS := 3
const GUN_ARC := 0.75           # rad either side of straight ahead
static var GUN_RATE := 30.0     # rounds per second
const GUN_TURN := 0.8           # rad/s
const GUN_SPREAD := 0.008
const GUN_RANGE := 110.0
const PUNCH := 1.5              # m a heavy round goes on through bodies
const RIFLE_EVERY := 0.7        # s between one man's shots
const RIFLE_RANGE := 60.0
const SHELL_EVERY := 2.6        # s between mortar shells
const SHELL_R := 6.5
const LOST := 0.15              # share of men left when the trench is given up

class Gun:
	var man := 0
	var eye := Vector3.ZERO
	var yaw := 0.0              # 0 = straight at the enemy
	var want := 0.0
	var on := false
	var cool := 0.0
	var model: Node3D

var lab: Lab
var side := 0
var first := 0                  # index of its first man in the shared list
var pos := PackedVector3Array()
var hp := PackedFloat32Array()
var took := PackedInt32Array()  # blows already counted
var owed := PackedFloat32Array() # struck, not yet felt
var cool := PackedFloat32Array()
var crew := PackedByteArray()   # 1 = serves a machine gun
var guns: Array[Gun] = []
var lost_at := -1.0
var rng := RandomNumberGenerator.new()
var _shell := 4.0

func setup(l: Lab, s: int) -> void:
	lab = l; side = s; first = s * MEN; rng.seed = 77      # the same dice on both sides
	for i in MEN:
		var u := -72.0 + 144.0 * i / (MEN - 1); var g := [7, 22, 37].find(i)
		if g >= 0: u = LabField.NESTS[g]
		var x: float = LabField.CX[s] + u; var z := lab.field.line_z(0, x) + 0.2
		pos.append(Vector3(x, lab.field.ground(x, z) + 1.2, z)); hp.append(l.toughness * (2.0 if g >= 0 else 1.0)); took.append(0); owed.append(0.0); cool.append(rng.randf() * RIFLE_EVERY); crew.append(int(g >= 0))
		if g >= 0:
			var q := Gun.new(); q.man = i; q.eye = Vector3(x, lab.field.ground(x, z + 5.0) + LabField.NEST_H, z); q.model = lab.gun_model(); q.model.position = q.eye; guns.append(q)

func alive() -> int:
	var t := 0
	for h in hp: t += int(h > 0.0)
	return t

func firing() -> int:
	var t := 0
	for g in guns: t += int(hp[g.man] > 0.0)
	return t

## Distance a shot travels before the ground stops it.
func reach(o: Vector3, d: Vector3, far: float) -> float:
	var t := 5.0
	while t < far:
		var p := o + d * t
		if lab.field.ground(p.x, p.z) > p.y: return t
		t += 1.5
	return far

func step(dt: float) -> void:
	var sw := lab.swarm
	var blows := sw.out.slice(16 + first, 16 + first + MEN)
	for i in MEN:                   # blows the swarm has struck; at most 4 a second count on one man
		var b := blows[i]
		if b > took[i] and hp[i] > 0.0:
			owed[i] = minf(owed[i] + b - took[i], 4.0); took[i] = b
		if owed[i] > 0.0 and hp[i] > 0.0:
			var hit := minf(owed[i], 4.0 * dt); owed[i] -= hit; hp[i] -= hit
			if hp[i] <= 0.0: lab.man_down(first + i); if crew[i]: sw.guns_changed = true
	if lost_at < 0.0 and alive() < MEN * LOST:
		lost_at = lab.clock
		for i in MEN: if hp[i] > 0.0: hp[i] = 0.0; lab.man_gone(first + i)
		sw.guns_changed = true
	if lost_at >= 0.0: return
	for k in guns.size(): _gun(guns[k], dt)
	for i in MEN:
		if hp[i] <= 0.0 or crew[i]: continue
		cool[i] -= dt
		if cool[i] > 0.0: continue
		cool[i] = RIFLE_EVERY * rng.randf_range(0.8, 1.2); _rifle(i)
	_shell -= dt
	if _shell <= 0.0: _shell = SHELL_EVERY; _mortar()

func _gun(g: Gun, dt: float) -> void:
	if hp[g.man] <= 0.0: g.on = false; g.model.rotation = Vector3(-0.6, 0, 0.3); return
	var t := lab.swarm.targets[first + g.man]; g.on = t.w > 0.5; g.cool -= dt
	if g.on: g.want = atan2(t.x - g.eye.x, g.eye.z - t.z)
	g.yaw = move_toward(g.yaw, g.want, GUN_TURN * dt); g.model.rotation = Vector3(0, -g.yaw, 0)
	if not g.on or absf(g.yaw - g.want) > 0.06: g.cool = maxf(g.cool, 0.0); return
	while g.cool <= 0.0:
		g.cool += 1.0 / GUN_RATE; var far := Vector2(t.x - g.eye.x, t.z - g.eye.z).length(); var a := g.yaw + rng.randfn(0, GUN_SPREAD)
		var d := Vector3(sin(a) * far, t.y + rng.randf_range(0.5, 1.1) - g.eye.y, -cos(a) * far).normalized()
		lab.fire(g.eye, d, reach(g.eye, d, GUN_RANGE + 15.0), PUNCH, side)

func _rifle(i: int) -> void:
	var a := lab.swarm.targets[first + i]
	if a.w < 0.5: cool[i] = 0.2; return
	var o := pos[i] + Vector3(0, 1.35, -0.6); var t := Vector3(a.x + rng.randfn(0, 0.25), a.y + 0.85, a.z + 0.3 + rng.randfn(0, 0.25))
	var d := (t - o).normalized(); lab.fire(o, d, reach(o, d, RIFLE_RANGE + 15.0), 0.0, side)

## Mortars fall on the biggest crowd the trench can see; with nothing in sight, blind into no-man's-land.
func _mortar() -> void:
	var best := 5; var at := Vector3.ZERO
	for k in 14:
		var i := rng.randi_range(int((LabField.CX[side] - 72 + 450) / 8), int((LabField.CX[side] + 72 + 450) / 8)); var j := rng.randi_range(int(340 / 8.0), int(472 / 8.0)); var c := lab.swarm.coarse[j * Swarm.CW + i]
		if at == Vector3.ZERO: at = Vector3(i * 8.0 - 446.0, 0, j * 8.0 - 496.0)      # blind, unless something better turns up
		if c > best: best = c; at = Vector3(i * 8.0 - 446.0, 0, j * 8.0 - 496.0)
	lab.shell(at + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), SHELL_R, 1.4, false)
