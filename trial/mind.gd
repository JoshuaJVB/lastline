class_name Mind extends RefCounted
## How one group of Warriors decides. One question: how do we get a carnifex in alive? With one in the trench the men do not last; with none they mostly do.
## 1 notice: only what its bugs have seen, or what has shot at them   2 imagine every way to send the carnifexes, against the guns it knows of (Foresee)
## 3 take the one after which the trench is empty soonest, or fewest men are left   4 ask again when something new turns up, and every few seconds: another way has to be clearly better.
## The small bugs go for everybody all the time: holding them back gained nothing in any test.

const REACH := 78.0              # m the group's synapse reaches: the width of the field from its middle
const PACE := 6.0                # m/s the Warriors walk
const THINK := 4.0               # s between two looks ahead when nothing new is known. Ours
const BETTER := 15.0             # s sooner another way has to be before they change their minds: about how far off the look ahead was against recorded runs
const PER_MAN := 5.0             # s a man left standing counts for, when a way does not empty the trench. Ours
const CELL := 4.0
const NX := 32                   # cells of the table of what is seen from where
const NZ := 78
const X0 := -64.0
const Z0 := -400.0

class Plan:
	var goals := []; var on := -1; var score := 0.0; var fell := -1.0; var men := 0      # for each carnifex the threat it goes for, -1 the nearest men; fell: s from the start of the battle

var f: Trial
var land: TrialLand
var watch: Watch
var known := {}                  # threat -> when it was noticed
var plan: Plan
var pos := Vector2.ZERO          # where the group is, or was
var log: Array = []              # every change of mind: when, who goes for what, when it thinks the trench is empty, men it thinks are left, the same for just running in
var clock := 0.0
var since := 0.0
var rng := RandomNumberGenerator.new()
var _low := []                   # per threat: cells in which it can hit a bug
var _tall := []                  # and a big creature
var _look := 0.0
var _think := 0.0
var _todo := []                  # ways still to be imagined, one each step
var _best: Plan
var _same: Plan                  # what they are doing now, imagined again
var _run_in: Plan
var _at: Array = []              # the carnifexes this is about
var _going := 0.0
var _to := Vector2.INF

func setup(trial: Trial, seed_: int) -> void:
	f = trial; land = f.land; watch = f.watch; rng.seed = seed_ + 900; pos = Vector2(0, -440)
	for t in watch.threats:
		var a := PackedByteArray(); var b := PackedByteArray(); a.resize(NX * NZ); b.resize(NX * NZ); var far: float = [Defence.REACH, Garrison.RIFLE_RANGE, Watch.LAS_FAR][t.kind]
		for j in NZ: for i in NX:
			var p := Vector2(X0 + (i + 0.5) * CELL, Z0 + (j + 0.5) * CELL); var e := p - Vector2(t.pos.x, t.pos.z); var l := e.length(); if l > far or absf(p.x) > 60.0: continue
			if t.kind == Watch.MG and absf(atan2(e.x, -e.y)) > Defence.ARC: continue
			if t.kind == Watch.LAS and e.y > 2.0: continue
			var g := land.ground(p.x, p.y); a[j * NX + i] = int(l < 5.0 or land.sees(t.pos, Vector3(p.x, g + 1.2, p.y))); b[j * NX + i] = int(l < 5.0 or land.sees(t.pos, Vector3(p.x, g + 3.0, p.y)))
		_low.append(a); _tall.append(b)

func _c(p: Vector2) -> int: return clampi(int((p.y - Z0) / CELL), 0, NZ - 1) * NX + clampi(int((p.x - X0) / CELL), 0, NX - 1)
func led() -> int: return f.horde.led(0)
func here(t: int) -> bool: return watch.threats[t].men > 0
func all_out() -> bool: return true

# --- notice

func _notice(dt: float) -> void:
	_look -= dt; if _look > 0.0 or f.horde.coarse.is_empty(): return
	_look = 0.4; var base := Horde.CW * Horde.CH; var eyes: Array[Vector2] = []
	for k in 40:
		var p := pos + Vector2(rng.randf_range(-REACH, REACH), rng.randf_range(-REACH, REACH)); if p.distance_to(pos) > REACH or absf(p.x) > 60.0: continue
		if f.horde.coarse[base + int((p.y + 500.0) / 8.0) * Horde.CW + int((p.x + 450.0) / 8.0)] > 0: eyes.append(p)
	for b in f.bodies: if b.alive and (b.kind < 3 or b.pos.distance_to(pos) < REACH): eyes.append(b.pos)
	for t in watch.threats:
		if known.has(t.n) or t.men == 0 or t.kind == Watch.LAS: continue      # a gun that has not fired is just another man in a trench
		if eyes.any(func(p: Vector2) -> bool: return _low[t.n][_c(p)] == 1 and p.distance_to(Vector2(t.pos.x, t.pos.z)) < 150.0): _learn(t.n)
## A shot came down here: whoever is in range of the synapse has seen where from.
func struck(t: int, at: Vector3) -> void: if not known.has(t) and Vector2(at.x, at.z).distance_to(pos) < REACH and f.leaders() > 0: _learn(t)
func _learn(t: int) -> void: known[t] = clock; if watch.threats[t].kind != Watch.SQUAD: _think = 0.0

# --- imagine and choose

func _beasts() -> Array: return f.bodies.filter(func(b: Trial.Body) -> bool: return b.kind == 3 and b.alive)

## Every way to send them: both at the nearest men, both at one gun, or one at a gun and the other at the men.
func _ways() -> Array:
	var guns := known.keys().filter(func(t: int) -> bool: return here(t) and watch.threats[t].kind != Watch.SQUAD); var out := [[-1, -1]]
	for t: int in guns: out.append_array([[t, t], [t, -1], [-1, t]])
	if _at.size() == 1: out = [[-1]]; for t: int in guns: out.append([t])
	return out

func _imagine(goals: Array) -> Plan:
	var s := Foresee.new(); var p := Plan.new(); s.run(self, _at, goals, known.keys()); p.goals = goals; p.men = s.men_left; p.fell = clock + s.over if s.over >= 0.0 else -1.0
	p.score = s.over if s.over >= 0.0 else Foresee.LONG + PER_MAN * s.men_left; var aims := goals.filter(func(t: int) -> bool: return t >= 0); p.on = aims[0] if aims else -1; return p

func _decide(dt: float) -> void:
	_think -= dt; var now := _beasts(); if now != _at and not _todo.is_empty(): _todo = []; _think = 0.0
	if now.is_empty(): plan = null; _at = now; return
	if _todo.is_empty():
		if _think > 0.0 or known.is_empty(): return
		_at = now; _todo = _ways(); _think = THINK; _best = null; _same = null
	var p := _imagine(_todo.pop_front()); if p.goals.max() < 0: _run_in = p
	if _best == null or p.score < _best.score: _best = p
	if p.goals == _now(): _same = p
	if not _todo.is_empty(): return
	if _same and _best.score > _same.score - BETTER: plan = _same; return      # not every new number is a reason to turn round
	plan = _best; for i in _at.size(): _at[i].goal = plan.goals[i]
	log.append([snappedf(clock, 0.1), plan.goals, snappedf(plan.fell, 1), plan.men, snappedf(_run_in.fell, 1), _run_in.men, known.has(8)])
	if f.talk: print("MIND %.0f %s  %s" % [clock, tell(), log[-1]])
func _now() -> Array: return _at.map(func(b: Trial.Body) -> int: return b.goal if b.goal >= 0 and here(b.goal) else -1)

## Where the Warriors themselves go: as near as they can and be seen by as few of the guns they know of as there are.
func _cover() -> Vector2:
	var best := pos; var least := 1e9; var left := known.keys().filter(here)
	for x in range(-45, 46, 3): for z in range(-290, -225, 3):
		var p := Vector2(x, z); var s := p.distance_to(Vector2(0, -260)) * 0.01 + p.distance_to(pos) * 0.004; for t: int in left: s += _tall[t][_c(p)] + _low[t][_c(p)]
		if s < least: least = s; best = p
	return best

func step(dt: float) -> void:
	clock += dt; since += dt; var hz := f.horde; hz.nodes[0] = Vector4(); hz.going[0] = 0.0; hz.want[0] = Vector4()
	if f.leaders() == 0: return
	_notice(dt); _decide(dt); _going += dt; hz.nodes[0] = Vector4(pos.x, pos.y, REACH, 1); hz.going[0] = _going; hz.want[0] = Vector4(0, TrialLand.TRENCH, 0, 0)
	var in_trench := false; for t in 8: in_trench = in_trench or here(t)
	if not in_trench and here(8) and known.has(8): var l := watch.threats[8].pos; hz.want[0] = Vector4(l.x, l.z, 8, 5.0)      # nobody else left
	if _to == Vector2.INF or (int(clock / 5.0) != int((clock - dt) / 5.0) and pos.distance_to(_to) < 2.0): _to = _cover()
	var e := _to - pos; if e.length() > 1.0 and f.middle().distance_to(pos) < 9.0: pos += e.normalized() * PACE * dt

# --- what is written on the screen

func _name(t: int) -> String:
	if t < 0: return "the nearest men"
	var g := watch.threats[t]; return "the %s %s" % ["machine gun" if g.kind == Watch.MG else "lascannon", "on the left" if g.pos.x < -20.0 else "on the right" if g.pos.x > 20.0 else "in the middle"]
func tell() -> String:
	if f.leaders() == 0: return "The Warriors are dead. Nobody leads the bugs any more."
	if plan == null: return "No carnifex left: everybody runs at the trench" if _beasts().is_empty() else "Everybody runs in. Nothing is known yet"
	var g := _now(); if g.size() == 1: return "The last carnifex goes for %s, the small ones for everybody" % _name(g[0])
	if g.size() == 2 and g[0] == g[1]: return "Both carnifexes go for %s, the small ones for everybody" % _name(g[0])
	return "One carnifex goes for %s, the other for %s" % [_name(g.max()), _name(g.min())] if g.size() == 2 else ""
