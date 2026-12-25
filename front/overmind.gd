class_name Overmind extends RefCounted
## The hive: one mind for the whole front. It knows all its broods and gives the orders; the bugs only hear them through a brood near them (synapse).
## The front has four branches. In each a gun brood holds the ground the bugs gather on, stands back and shoots at whoever does the most harm;
## broods with blades or claws wait there too and go in with the rush. The mind sends new broods where the Guard is weakest.
## Every creature is one Beast in `beasts`: its place there is its number in the shader, in the Guard's aim and in every shot that meets it.
## All numbers are ours: first guesses, then changed until the battles came out right.

const KINDS := ["blades", "gun", "claws"]
enum {BLADES, GUN, CLAWS}
const BRANCHES := 4
const FIGHTERS := [BLADES, CLAWS, BLADES, CLAWS, BLADES, BLADES]      # broods that go in; every branch gets one to start with, the rest go where the mind wants them
const SIZE := 3                  # Warriors to a brood
const TALL := 3.4                # m, as they are drawn (art/warrior.py)
const STOOPED := 2.0             # m of him to be seen on the way up and in cover, unless he has just fired
const HP := [280.0, 260.0, 380.0]    # rounds of a machine gun; a rifle shot counts a quarter
const REACH_HOLD := 105.0        # m the synapse of a gun brood reaches
const REACH_FIGHT := 45.0        # m, of a brood that goes in
const SPEED := 5.0               # m/s on the way up
const CHARGE := 7.0              # m/s going in. A bug does 6 to 8
const RETURN := 40.0             # s before a dead brood is replaced
const RUSH := 44.0               # s: 34 until the last bugs have started, the rest to get there
const FIRST := 34.0              # s into the rush the first bugs reach the trench
const BEHIND := 6.0              # s after them the broods do
const PATIENCE := 60.0
const STORM := 70.0              # bugs waiting for every man in a strongpoint before it is stormed; with fewer they are sent past, where the fewest guns can hit
const APART := 3.4               # m between the creatures of a brood
const SCENT := 30.0              # m a fighter notices men from
const ARM := [3.2, 0.0, 2.8]     # m it can strike
const EVERY := [0.8, 0.0, 1.3]   # s between blows
const HITS := [2, 0, 1]          # men one blow can reach
const HURTS := [5.0, 0.0, 14.0]  # a man takes 10, one behind a machine gun 20
const SHOT_FAR := 190.0          # m the gun brood shoots
const SALVO := 3                 # shots one after the other
const PAUSE := 3.2               # s between salvoes; half that during a rush
const FLY := 95.0                # m/s
const AIM := 0.40                # chance that a shot hits the man it was meant for: he stands in a trench
const SHOT_HURTS := 6.0
const PIN_R := 4.5               # m round where it lands: men there keep their heads down
const PIN := 2.6                 # s
const LEAVES := 7.0              # s without a man in reach before a brood goes back to its branch

class Beast:
	var n: int; var brood: int; var kind: int; var slot: int; var pos := Vector2.ZERO; var y := 0.0; var yaw := 0.0; var hp := 0.0; var alive := false; var fall := 9.0; var charge := false; var prey := -1; var look := 0.0; var cool := 0.0; var struck := -9.0; var shot := -9.0; var left := 0; var spot := 0.0; var kills := 0; var wounds := [0.0, 0.0]
class Brood:
	var q: int; var kind: int; var branch := 0; var pos := Vector2.ZERO; var path := PackedVector2Array(); var plan := 0.0; var mode := COME; var wait := 0.0; var start := 0.0; var quiet := 0.0; var place := Vector2.INF
class Branch:
	var n: int; var home: float; var rush := 0.0; var since := 0.0; var aim := Vector4(); var place := Vector2.ZERO; var forward := false; var line := -9; var waiting := 0; var lead := -1
enum {COME, WAIT, IN}

var b: Battle
var land: Land
var men: Garrison
var horde: Horde
var beasts: Array[Beast] = []
var broods: Array[Brood] = []
var branches: Array[Branch] = []
var clock := 0.0
var rushes := 0
var went := [0, 0, 0]            # rushes at a trench, at a strongpoint, past one
var did := {"broods lost": 0, "warriors lost": 0, "men cut down": 0, "men shot": 0, "shots": 0, "times pinned": 0, "crews shot": 0}
var fast := false                # tests: broods are there at once
var _air: Array = []             # shots under way: when they land, at whom, where, hit or not
var _planned := false
var log: Array = []              # tests: of every one that fell: when, kind, on the way / waiting / going in, m before the line, hurt by bullets and shells, men it killed, which
var rng := RandomNumberGenerator.new()

func setup(battle: Battle, seed_: int) -> void:
	b = battle; land = b.land; men = b.men; horde = b.horde; rng.seed = seed_ + 5000
	for n in BRANCHES: var r := Branch.new(); r.n = n; r.home = -330.0 + 220.0 * n; branches.append(r); _brood(GUN, n)
	for i in FIGHTERS.size(): _brood(FIGHTERS[i], i % BRANCHES)
	for u in broods: _arrive(u); u.wait = 0.0

func _brood(kind: int, branch: int) -> void:
	var u := Brood.new(); u.q = broods.size(); u.kind = kind; u.branch = branch; broods.append(u)
	for i in SIZE: var s := Beast.new(); s.n = beasts.size(); s.brood = u.q; s.kind = kind; s.slot = i; beasts.append(s)

func of(u: Brood) -> Array: return beasts.slice(u.q * SIZE, u.q * SIZE + SIZE)
func living(u: Brood) -> int:
	var t := 0; for i in SIZE: t += int(beasts[u.q * SIZE + i].alive)
	return t
func alive() -> int:
	var t := 0; for s in beasts: t += int(s.alive)
	return t
func reach(u: Brood) -> float: return REACH_HOLD if u.kind == GUN else REACH_FIGHT

func _arrive(u: Brood) -> void:
	if u.kind != GUN: u.branch = _where()
	u.pos = Vector2(clampf(branches[u.branch].home + rng.randf_range(-40, 40), -425, 425), -466.0 if clock > 0.0 or u.kind != GUN else -420.0); u.path = PackedVector2Array(); u.plan = 0.3 + 0.2 * u.q; u.mode = COME; u.place = Vector2.INF; u.wait = RETURN
	for s: Beast in of(u): s.alive = true; s.hp = HP[u.kind]; s.kills = 0; s.wounds = [0.0, 0.0]; s.pos = u.pos + _slot(s, Vector2(0, 1)); s.fall = 0.0; s.charge = false; s.prey = -1; s.cool = rng.randf_range(0.0, 2.0); s.yaw = 0.0; s.spot = (s.slot - 1.0) * 7.0

## Where the next brood is worth the most: a branch without one first, then where the fewest men hold the line.
func _where() -> int:
	var best := 0; var least := 1e9
	for r in branches:
		var here := 0; for u in broods: here += int(u.kind != GUN and u.branch == r.n and living(u) > 0)
		var few := 0; for k in Garrison.SECS: if absf(Garrison.mid(k) - r.home) < 110.0: few += men.men_of(mini(men.held[k], Garrison.LAST), k).size()
		var v := here * 60.0 + few + rng.randf() * 10.0; if v < least: least = v; best = r.n
	return best

func hurt(n: int, d: float, by := 0) -> void:      # by: 0 bullets, 1 shells
	var s := beasts[n]; if not s.alive: return
	s.hp -= d; s.wounds[by] += d; if s.hp > 0.0: return
	log.append([clock, s.kind, broods[s.brood].mode if broods[s.brood].mode != IN else (IN if s.charge else WAIT), b.hold_z(s.pos.x) - s.pos.y, s.wounds.duplicate(), s.kills, s.n])
	s.alive = false; s.fall = 0.0; s.charge = false; did["warriors lost"] += 1
	if living(broods[s.brood]) == 0: did["broods lost"] += 1; broods[s.brood].wait = RETURN; b.tell_brood("dead", Garrison.sec_of(s.pos.x), broods[s.brood].kind)

func burst(p: Vector3, r: float, d: float) -> void:
	for s in beasts: if s.alive and s.pos.distance_to(Vector2(p.x, p.z)) < r + 0.8: hurt(s.n, d, 1)

## How many fighters are close: that is frightening.
func near(p: Vector3, r: float) -> int:
	var t := 0; for s in beasts: if s.alive and s.kind != GUN and absf(s.pos.x - p.x) < r and s.pos.distance_to(Vector2(p.x, p.z)) < r: t += 1
	return t

func step(dt: float) -> void:
	clock += dt; _planned = false
	for r in branches: _direct(r, dt)
	for u in broods: _move(u, dt)
	for s in beasts: if s.alive: _live(s, broods[s.brood], dt)
	for s in beasts: if not s.alive: s.fall += dt
	_land()
	for u in broods:
		var on := living(u) > 0; var r := branches[u.branch]; var going := r.rush > 0.0
		horde.nodes[u.q] = Vector4(u.pos.x, u.pos.y, reach(u), 1) if on else Vector4(); horde.going[u.q] = RUSH - r.rush + 0.01 if on and going else 0.0; horde.want[u.q] = r.aim if going else Vector4()
	for s in beasts: horde.bigs[s.n] = Vector4(s.pos.x, s.y, s.pos.y, TALL if s.charge or clock - s.shot < 3.0 else STOOPED) if s.alive else Vector4()

# --- the mind: what each branch does

func _direct(r: Branch, dt: float) -> void:
	r.rush = maxf(r.rush - dt, 0.0); r.since += dt; r.waiting = 0; r.lead = -1
	for u in broods:
		if u.branch != r.n or living(u) == 0: continue
		r.waiting += horde.waiting(u.q); if r.lead < 0 and u.mode != IN: r.lead = u.q
	if r.lead < 0: r.forward = false; return
	var l := broods[r.lead]; r.forward = l.mode == WAIT; r.place = l.pos
	if r.rush > 0.0 or not r.forward or r.since < 3.0: return
	if r.waiting > b.enough or (r.since > PATIENCE and r.waiting > b.enough * 0.4):
		r.rush = RUSH; r.since = -RUSH * 0.6; rushes += 1; r.aim = _aim(r); went[int(r.aim.z)] += 1
		for u in broods: if u.branch == r.n and u.kind != GUN and u.mode == WAIT and living(u) > 0: _send(u, r)

## A brood goes in: it starts so late that the first bugs are at the trench before it.
func _send(u: Brood, r: Branch) -> void:
	var t := _goal(u, r); u.mode = IN; u.quiet = 0.0; u.start = clock + maxf(FIRST + BEHIND - u.pos.distance_to(t) / CHARGE, 0.5)

func _goal(u: Brood, r: Branch) -> Vector2:
	if r.aim.z == 1.0 and r.rush > 0.0: return Vector2(r.aim.x, r.aim.y)
	var x := r.aim.x if r.aim.z == 2.0 and r.rush > 0.0 else u.pos.x
	return Vector2(x, b.hold_z(x))

## Against the strongpoints there is a choice: with enough bugs the one ahead is stormed; else past it, on the side fewer guns can hit.
func _aim(r: Branch) -> Vector4:
	var k := Garrison.sec_of(r.place.x); if men.held[k] != Garrison.LAST: return Vector4()
	var n := Garrison.fort_of(k); var f := b.plan.forts[n]
	if r.waiting > STORM * men.men_of(Garrison.LAST, k).size(): return Vector4(f.c.x, f.c.y, 1, 0)
	var best := Vector4(); var least := 1e9
	for g: int in [n - 2, n]:
		if g < 0 or g > b.plan.forts.size() - 3: continue
		var a := b.plan.forts[g].c; var c := b.plan.forts[g + 2].c; var x := (a.x + c.x) * 0.5; var fire := 0.0
		for j in range(-6, 5): for i in range(-2, 3): fire += _bits(horde.vis[land.cell_of(Vector2(x + i * 6.0, b.plan.z_at(Garrison.LAST, x) + j * 8.0)).y * Field.GW + land.cell_of(Vector2(x + i * 6.0, 0)).x] & 127)
		fire += absf(x - r.place.x) * 0.3; if fire < least: least = fire; best = Vector4(x, 0, 2, clampf((c.x - a.x) * 0.5 - 34.0, 8.0, 40.0))
	return best

func _bits(m: int) -> int: return (m & 127) + ((m >> 30) & 1) + ((m >> 31) & 1)
func _hidden(p: Vector2) -> bool: var c := land.cell_of(p); return horde.vis[c.y * Field.GW + c.x] == 0

# --- a brood on its way, and waiting

func _slot(s: Beast, way: Vector2) -> Vector2:      # one ahead, two behind him to the sides
	return way * APART * 0.6 if s.slot == 1 else -way * APART * 0.4 + way.orthogonal() * APART * (0.8 if s.slot == 0 else -0.8)

func _move(u: Brood, dt: float) -> void:
	var mid := Vector2.ZERO; var n := 0; for s: Beast in of(u): if s.alive: mid += s.pos; n += 1
	if n == 0:
		u.wait -= dt; if u.wait <= 0.0: _arrive(u)
		return
	mid /= n
	if u.mode == IN:
		u.pos = mid; if clock < u.start: return
		u.quiet = 0.0 if of(u).any(func(s: Beast) -> bool: return s.alive and s.prey >= 0) else u.quiet + dt
		if branches[u.branch].rush <= 0.0 and u.quiet > LEAVES:
			u.mode = COME; u.plan = 0.0; u.path = PackedVector2Array(); u.place = Vector2.INF; for s: Beast in of(u): s.charge = false
		return
	var r := branches[u.branch]; u.plan -= dt
	if r.lead == u.q:
		var h := men.held[Garrison.sec_of(u.pos.x)]
		if h != r.line and r.rush <= 0.0: u.plan = minf(u.plan, 1.0); r.line = h
	elif r.place.distance_to(u.place) > 30.0 and u.place != Vector2.INF and r.forward: u.plan = minf(u.plan, 2.0)
	if u.plan <= 0.0 and not _planned and not horde.vis.is_empty():
		_planned = true; u.plan = 45.0; var goal := _ground(r) if r.lead == u.q or r.lead < 0 else _beside(u, r); u.place = r.place; u.path = _way(u.pos, goal)
	if u.path.is_empty(): u.mode = WAIT; return
	u.mode = COME; if mid.distance_to(u.pos) > 9.0: return      # wait for the slow ones
	var to := u.path[0] - u.pos; if to.length() < 1.0: u.path = u.path.slice(1)
	else: u.pos += to.normalized() * SPEED * dt

## Quietest way there: the cells guns can see cost more.
func _way(from: Vector2, goal: Vector2) -> PackedVector2Array:
	var c0 := land.cell_of(Vector2(minf(from.x, goal.x) - 60, minf(from.y, goal.y) - 6)); var c1 := land.cell_of(Vector2(maxf(from.x, goal.x) + 60, maxf(from.y, goal.y) + 6))
	var v := horde.vis; var w := Field.GW
	for j in range(maxi(c0.y, 2), mini(c1.y, Land.ROWS - 3) + 1):
		for i in range(maxi(c0.x, 2), mini(c1.x, w - 3) + 1):
			var k := j * w + i; var m := v[k]; var edge := 0 if m != 0 else int(v[k - 2] != 0) + int(v[k + 2] != 0) + int(v[k - 2 * w] != 0) + int(v[k + 2 * w] != 0)      # three abreast and tall: not along the edge of cover either
			land.nav.set_point_weight_scale(Vector2i(i, j), 1.0 + (3.0 * edge if m == 0 else 12.0 * _bits(m)))
	return land.route_quiet(from, goal)

## Where the bugs of a branch gather: deep cover 40 to 190 m from the men. From the best of them the one where a Warrior, twice as tall as a bug, can see over the edge and shoot.
func _ground(r: Branch) -> Vector2:
	var all := []; var guns := _targets(r.home, 130.0)
	for x in range(int(r.home) - 70, int(r.home) + 71, 4):
		for d in range(40, 191, 6):
			var z := b.hold_z(x) - d; var c := land.cell_of(Vector2(x, z)); var hid := 0; if z < -455.0: continue
			for j in range(-2, 3): for i in range(-2, 3): hid += int(horde.vis[clampi(c.y + j, 0, Land.ROWS - 1) * Field.GW + clampi(c.x + i, 0, Field.GW - 1)] == 0)
			all.append([hid * 3.0 - absf(x - r.place.x if r.place != Vector2.ZERO else x - r.home) * 0.08 - d * 0.05 - (0.0 if horde.vis[c.y * Field.GW + c.x] == 0 else 60.0), Vector2(x, z)])
	if all.is_empty(): return Vector2(r.home, b.hold_z(r.home) - 45.0)
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0]); var best: Vector2 = all[0][1]; var top := -1e9
	for e: Array in all.slice(0, 24):
		var v: float = e[0]; var eye := Vector3(e[1].x, land.ground(e[1].x, e[1].y) + 2.7, e[1].y); var saw := 0
		for t: Vector3 in guns.slice(0, 5): saw += int(eye.distance_to(t) < SHOT_FAR and land.sees(eye, t))
		v += 6.0 * mini(saw, 3); if v > top: top = v; best = e[1]
	return best

## A brood that will go in waits near the gun brood, in the same cover, a little nearer to the men.
func _beside(u: Brood, r: Branch) -> Vector2:
	var best := r.place; var top := -1e9; var side := -1.0 if u.q % 2 else 1.0
	for x in range(-32, 33, 4):
		for z in range(-16, 33, 4):
			var p := r.place + Vector2(x, z); if absf(p.x) > 430.0 or p.y < -460.0: continue
			var v := (30.0 if _hidden(p) else 0.0) + (8.0 if _hidden(p + Vector2(3, 0)) and _hidden(p - Vector2(3, 0)) and _hidden(p + Vector2(0, 3)) else 0.0) + z * 0.1 - 10.0 * float(Vector2(x, z).length() < 11.0) - absf(x - side * 16.0) * 0.12
			for o in broods: if o != u and o.kind != GUN and living(o) > 0 and o.mode == WAIT and o.pos.distance_to(p) < 9.0: v -= 25.0
			if v > top: top = v; best = p
	return best

# --- each creature

func _live(s: Beast, u: Brood, dt: float) -> void:
	s.cool -= dt; var to := Vector2.ZERO; var pace := SPEED * 1.35; var face := Vector2.ZERO
	if u.mode == IN and clock >= u.start:
		if not s.charge: s.charge = true
		s.look -= dt; if s.look <= 0.0: s.look = 0.35 + 0.1 * rng.randf(); s.prey = _prey(s)
		pace = CHARGE
		if s.prey >= 0:
			var m := men.pos[s.prey]; face = Vector2(m.x, m.z) - s.pos
			if face.length() > ARM[s.kind] * 0.8: to = face
			if face.length() < ARM[s.kind] and s.cool <= 0.0: _strike(s)
		else: to = _goal(u, branches[u.branch]) + Vector2(s.spot, 0) - s.pos; if to.length() < 3.0: to = Vector2.ZERO
	else:
		var way := Vector2(0, 1) if u.path.is_empty() else (u.path[mini(3, u.path.size() - 1)] - u.pos).normalized(); if way == Vector2.ZERO: way = Vector2(0, 1)
		to = u.pos + _slot(s, way) - s.pos if u.mode != IN else Vector2.ZERO; if to.length() < 0.6: to = Vector2.ZERO; face = Vector2(0, 1)
	if s.kind == GUN: _shoot(s, u, dt); if s.prey >= 0 and to == Vector2.ZERO: face = Vector2(men.pos[s.prey].x, men.pos[s.prey].z) - s.pos
	for i in SIZE: var o := beasts[s.brood * SIZE + i]; if o != s and o.alive: var e := s.pos - o.pos; var l := e.length(); if l < 2.2: to += (e / l if l > 0.05 else Vector2(1, 0)) * (2.2 - l) * 2.0
	if to != Vector2.ZERO:
		var go := minf(pace, to.length() * 2.0) * (0.7 if land.mask[int(s.pos.y + 500.0) * Field.W + int(s.pos.x + 450.0)] < -0.6 else 1.0)      # climbing through a trench
		s.pos += to.normalized() * go * dt; if go > 1.0 and s.struck < clock - 0.4: face = to
	if face.length() > 0.2: s.yaw = lerp_angle(s.yaw, atan2(face.x, face.y), 1.0 - exp(-6.0 * dt))
	s.y = land.ground(s.pos.x, s.pos.y)

## Blades take whoever is nearest. Claws go for the machine guns: they are there to break strongpoints open.
func _prey(s: Beast) -> int:
	var best := -1; var least := SCENT; var p := s.pos
	for i in Garrison.MAX:
		var st := men.state[i]; if st != Garrison.POST and st != Garrison.GO: continue
		var m := men.pos[i]; var dx := absf(m.x - p.x); if dx > SCENT: continue
		var d := Vector2(dx, m.z - p.y).length(); if d > SCENT: continue
		if s.kind == CLAWS and men.gun_of(i) >= 0: d *= 0.4
		if i == s.prey: d -= 3.0
		if d < least: least = d; best = i
	return best

func _strike(s: Beast) -> void:
	s.cool = EVERY[s.kind]; s.struck = clock; var left: int = HITS[s.kind]; var hit := [s.prey]
	if left > 1: for i in Garrison.MAX: if i != s.prey and (men.state[i] == Garrison.POST or men.state[i] == Garrison.GO) and absf(men.pos[i].x - s.pos.x) < ARM[s.kind] and Vector2(men.pos[i].x, men.pos[i].z).distance_to(s.pos) < ARM[s.kind]: hit.append(i); if hit.size() >= left: break
	for i: int in hit: if men.hurt(i, HURTS[s.kind]): did["men cut down"] += 1; s.kills += 1
	if men.state[s.prey] != Garrison.POST and men.state[s.prey] != Garrison.GO: s.prey = -1; s.look = 0.0
	if broods[s.brood].quiet == 0.0 and s.kills == 1: b.tell_brood("in", Garrison.sec_of(s.pos.x), s.kind)

# --- the gun broods

## Men it could shoot at near x: those behind machine guns, nearest first.
func _targets(x: float, wide: float) -> Array:
	var all := []; for g in b.plan.guns.size(): var p := b.plan.guns[g].pos; if absf(p.x - x) < wide and men.crewed[g]: all.append(p)
	all.sort_custom(func(p: Vector3, q: Vector3) -> bool: return absf(p.x - x) - p.z < absf(q.x - x) - q.z); return all

func muzzle(s: Beast) -> Vector3: return Vector3(s.pos.x, s.y + 2.5, s.pos.y) + Vector3(sin(s.yaw), 0, cos(s.yaw)) * 1.5

func _shoot(s: Beast, u: Brood, _dt: float) -> void:
	if s.cool > 0.0: return
	if s.left <= 0:
		s.cool = 0.8; if s.prey < 0 or not _sees(s, s.prey) or rng.randf() < 0.3: s.prey = _mark(s)
		if s.prey < 0: return
		s.left = SALVO
	if s.prey < 0 or (men.state[s.prey] != Garrison.POST and men.state[s.prey] != Garrison.GO): s.left = 0; s.prey = -1; return
	s.left -= 1; s.cool = 0.28 if s.left > 0 else PAUSE * rng.randf_range(0.8, 1.2) * (0.5 if branches[u.branch].rush > 0.0 else 1.0)
	var o := muzzle(s); var hit := rng.randf() < AIM; var at := men.pos[s.prey] + Vector3(0, 1.2, 0) + (Vector3.ZERO if hit else Vector3(rng.randf_range(-2.2, 2.2), rng.randf_range(-0.6, 0.5), rng.randf_range(-1.6, 0.6)))
	var t := o.distance_to(at) / FLY; _air.append([clock + t, s.prey, at, hit]); s.shot = clock; did["shots"] += 1; b.trace(o, at, t, 2.0)

func _sees(s: Beast, i: int) -> bool:
	if men.state[i] != Garrison.POST: return false
	var p := men.pos[i]; return Vector2(p.x, p.z).distance_to(s.pos) < SHOT_FAR and land.sees(Vector3(s.pos.x, s.y + 2.6, s.pos.y), p + Vector3(0, 1.4, 0))

## Whoever does the most harm: a machine gun that is firing, then any machine gun, then riflemen. A few are looked at each time, not all.
func _mark(s: Beast) -> int:
	var near_ := []
	for p in men.posts:
		if p.man < 0 or men.state[p.man] != Garrison.POST: continue
		var d := Vector2(p.at.x, p.at.z).distance_to(s.pos); if d > SHOT_FAR: continue
		if p.gun < 0 and rng.randf() > 0.12: continue
		near_.append([d * (0.45 if p.gun >= 0 else 1.0) * rng.randf_range(0.7, 1.3), p.man])
	near_.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for e: Array in near_.slice(0, 5): if _sees(s, e[1]): return e[1]
	return -1

func _land() -> void:
	for k in range(_air.size() - 1, -1, -1):
		var a: Array = _air[k]; if clock < a[0]: continue
		_air.remove_at(k); var i: int = a[1]; var at: Vector3 = a[2]; b.splash(at)
		did["times pinned"] += men.duck(at, PIN_R, PIN)
		if a[3] and men.state[i] == Garrison.POST and men.pos[i].distance_to(at) < 2.5: var g := men.gun_of(i); if men.hurt(i, SHOT_HURTS): did["men shot"] += 1; did["crews shot"] += int(g >= 0)
