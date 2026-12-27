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
const FLY := 95.0                # m/s
const AIM := [0.55, 0.22]        # chance that a shot hits the man it was meant for, at 40 m and at SHOT_FAR; a third less if he has his head down
const SHOT_HURTS := 6.0
const PIN_R := 4.5               # m round where it lands: men there keep their heads down
const PIN := 2.6                 # s
const WIDE := 0.024              # rad a miss goes astray to the sides, and half of that up or down
const FLINCH := 30.0             # wounds after which one that stepped up to shoot drops back
const DRIVEN := 60.0             # wounds a brood takes on its way before it runs for the nearest cover
const PEEK := 7                  # cells of 2 m round its place in cover where it looks for a spot to shoot from
const LATER := 14.0              # s the charge at a pinned stretch comes after the first wave, as in the shader
const STRETCH := 30.0            # m to either side of the place in the trench that is pinned down and then charged
const ASIDE := 100.0             # m from its own place a branch looks for the weakest stretch
const LEAVES := 7.0              # s without a man in reach before a brood goes back to its branch

class Beast:
	var n: int; var brood: int; var kind: int; var slot: int; var pos := Vector2.ZERO; var y := 0.0; var yaw := 0.0; var hp := 0.0; var alive := false; var fall := 9.0; var charge := false; var prey := -1; var look := 0.0; var cool := 0.0; var struck := -9.0; var shot := -9.0; var left := 0; var spot := 0.0; var kills := 0; var wounds := [0.0, 0.0]
	var act := 0; var until := 0.0; var den := Vector2.INF; var den_of := Vector2.INF; var nest := Vector2.INF; var hp0 := 0.0; var bursts := 0      # a gun Warrior's place in cover, and the spot he steps up to
class Brood:
	var q: int; var kind: int; var branch := 0; var pos := Vector2.ZERO; var path := PackedVector2Array(); var plan := 0.0; var mode := COME; var wait := 0.0; var start := 0.0; var quiet := 0.0; var place := Vector2.INF
	var tries := []; var found := PackedVector2Array(); var worth := -1e9; var wants := -1.0; var bled := 0.0; var runs := false; var back := false
class Branch:
	var n: int; var home: float; var rush := 0.0; var long := RUSH; var since := 0.0; var aim := Vector4(); var place := Vector2.ZERO; var forward := false; var line := -9; var waiting := 0; var lead := -1; var far := 255.0; var least := 0.0; var spot := 0.0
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
var went := [0, 0, 0, 0]         # rushes at a trench, at a strongpoint, past one, at a stretch of trench pinned down first
var pins := true                 # tests: false = a rush at a trench goes over it as wide as it stands
var rushed: Array = []           # tests: when, which branch, where to
var did := {"broods lost": 0, "warriors lost": 0, "men cut down": 0, "men shot": 0, "shots": 0, "times pinned": 0, "crews shot": 0}
## Where the flood is thick is the hive's to say: one branch gets the weight, the rest of the front makes do with less. The flood as a whole stays the same.
var heavy := -1                  # the branch that has it
var weight_x := 0.0              # where the flood is thickest; slides along the front to that branch
var weighs := true               # tests: false = it swells here and there by itself, and nobody means anything by it
var thin := 0.25                 # what comes in elsewhere, against 1 at the thickest place. Ours
var holds_back := true           # the heavy branch keeps most of its bugs back until there are enough; false: it goes on as the others do, only with more
var plenty := 9000               # bugs waiting there that make it strike. Ours
var weighed: Array = []          # tests: when, which branch, why
var _lean_t := 0.0
var _struck := false
## What it knows of the trenches it knows from its own attacks: how many of those it sent got in. Beaten back: elsewhere next time. In: that is where the flood goes.
class Try:
	var t := 0.0; var branch := 0; var x := 0.0; var line := 0; var sent := 0; var got := 0; var near := 0; var fell := false; var till := 0.0; var worth := 0.0      # worth: -1 nobody got in .. 1 the line fell or many did
var tries: Array[Try] = []       # attacks whose outcome it knows
var _under: Array[Try] = []      # attacks under way
var learns := 9.0                # how much that weighs against what the ground looks like (guns in sight of it: about -6 to 6). Ours; 0 = it learns nothing
const FORGETS := 150.0           # s: men move about, what it knows gets old
const ALIKE := 45.0              # m along the trench a result says something about
const ENOUGH_IN := 0.05          # of those sent in the trench at once: a success
const TESTS := 95.0              # s at most of attacks everywhere before the flood gets its first thick place
const SLIDES := 14.0             # m/s the thick place moves along the front
const BUILDS := 100.0            # s at most before it strikes with what there is
const RUNS := 7.6                # m/s, as in the shader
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
	u.pos = Vector2(clampf(branches[u.branch].home + rng.randf_range(-40, 40), -425, 425), -466.0 if clock > 0.0 or u.kind != GUN else -420.0); u.path = PackedVector2Array(); u.plan = 0.3 + 0.2 * u.q; u.mode = COME; u.place = Vector2.INF; u.wait = RETURN; u.tries = []; u.wants = -1.0; u.bled = 0.0; u.runs = false; u.back = false
	for s: Beast in of(u): s.alive = true; s.hp = HP[u.kind]; s.kills = 0; s.wounds = [0.0, 0.0]; s.pos = u.pos + _slot(s, Vector2(0, 1)); s.fall = 0.0; s.charge = false; s.prey = -1; s.cool = rng.randf_range(0.0, 2.0); s.yaw = 0.0; s.spot = (s.slot - 1.0) * 7.0; s.act = 0; s.den = Vector2.INF; s.den_of = Vector2.INF; s.left = 0

## Where the next brood is worth the most: a branch without one first, then where it looks weakest.
func _where() -> int:
	var best := 0; var least := 1e9
	for r in branches:
		var here := 0; for u in broods: here += int(u.kind != GUN and u.branch == r.n and living(u) > 0)
		var v := here * 60.0 - 60.0 * float(r.n == heavy) + 4.0 * r.least + rng.randf() * 10.0; if v < least: least = v; best = r.n
	return best

func hurt(n: int, d: float, by := 0) -> void:      # by: 0 bullets, 1 shells
	var s := beasts[n]; if not s.alive: return
	s.hp -= d; s.wounds[by] += d; broods[s.brood].bled += d; if s.hp > 0.0: return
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
	clock += dt; _planned = false; _learn(); _weigh(dt)
	for r in branches: _direct(r, dt)
	for u in broods: _move(u, dt)
	for s in beasts: if s.alive: _live(s, broods[s.brood], dt)
	for s in beasts: if not s.alive: s.fall += dt
	_land()
	for u in broods:
		var on := living(u) > 0; var r := branches[u.branch]; var going := r.rush > 0.0
		horde.nodes[u.q] = Vector4(u.pos.x, u.pos.y, reach(u), 1) if on else Vector4(); horde.going[u.q] = r.long - r.rush + 0.01 if on and going else 0.0; horde.want[u.q] = r.aim + Vector4(0, 0, r.far * 0.001 if r.aim.z == 5.0 else 0.0, 0) if going else Vector4()
	for s in beasts: horde.bigs[s.n] = Vector4(s.pos.x, s.y, s.pos.y, TALL if s.charge or clock - s.shot < 3.0 else STOOPED) if s.alive else Vector4()

# --- the mind: what each branch does

## It stays with one branch until that one has struck, or for as long as a strike would take; then it goes where the trench is weakest, somewhere else.
func _weigh(dt: float) -> void:
	if not weighs: horde.weight = 0.0; return
	_lean_t += dt; var why := ""
	if heavy < 0: why = "first" if clock > TESTS or (tries.size() >= BRANCHES and tries.any(func(e: Try) -> bool: return e.worth > 0.0)) else ""
	elif _struck and branches[heavy].rush <= 0.0: why = "struck"
	elif _lean_t > BUILDS * 1.6: why = "long enough"
	if why != "":
		var best := -1; var least := 1e9
		for r in branches:
			if not r.forward: continue
			_weak(r); if r.least < least: least = r.least; best = r.n
		if best >= 0: weight_x = branches[best].spot if heavy < 0 else weight_x; heavy = best; _lean_t = 0.0; _struck = false; weighed.append([clock, heavy, why, branches[heavy].spot])
	if heavy >= 0: weight_x = move_toward(weight_x, branches[heavy].spot, SLIDES * dt); horde.weight = floorf(weight_x + 1000.0) + thin * 0.9
	else: horde.weight = 1000.99      # the same everywhere

func _try(r: Branch) -> void:
	var e := Try.new(); e.t = clock; e.branch = r.n; e.x = r.aim.x if r.aim.z > 0.0 else r.place.x; e.line = men.held[Garrison.sec_of(e.x)]; e.sent = maxi(r.waiting, 1); e.till = clock + r.long - 1.0; _under.append(e)
func _learn() -> void:
	for e: Try in _under.duplicate():
		for k: int in [Garrison.sec_of(e.x - 20.0), Garrison.sec_of(e.x + 20.0)]: if e.line < Garrison.LINES: e.got = maxi(e.got, men.bugs[e.line][k]); e.fell = e.fell or men.held[k] > e.line
		e.near = maxi(e.near, _before(e.x, e.line)); var most := ENOUGH_IN * e.sent      # nobody in: then how many came close
		e.worth = 1.0 if e.fell else clampf(e.got / most, 0.0, 1.0) * 1.75 + clampf(e.near / most, 0.0, 1.0) * 0.25 - 1.0
		if e.worth >= 1.0 or clock > e.till: _under.erase(e); e.t = clock; tries.append(e)
	tries = tries.filter(func(e: Try) -> bool: return clock - e.t < FORGETS * 3.0)
## Bugs from the trench to 32 m before it, 36 m to either side.
func _before(x: float, l: int) -> int:
	var t := 0; var z := b.plan.z_at(mini(l, Garrison.LAST), clampf(x, -439, 439))
	for j in 4: for i in range(-4, 5): t += horde.coarse[Horde.CW * Horde.CH + clampi(int((z - j * 8.0 - 2.0 + 500.0) / 8.0), 0, Horde.CH - 1) * Horde.CW + clampi(int((x + i * 8.0 + 450.0) / 8.0), 0, Horde.CW - 1)]
	return t
## -1: beaten back there lately, 1: got in there.
func known(x: float) -> float:
	var v := 0.0; for e in tries: var here := exp(-pow((x - e.x) / ALIKE, 2.0)); v = v * (1.0 - 0.85 * here) + e.worth * here * exp(-(clock - e.t) / FORGETS)      # oldest first: the latest word on a place counts most
	return v

## The branch with the weight: small attacks meanwhile, so that it is never quiet there, and then everything at once.
func _heavy(r: Branch) -> void:
	if not _struck and (r.waiting > plenty or _lean_t > BUILDS):
		r.aim = _weak(r); r.aim.z = 5.0; r.aim.w = 34.0; r.far = clampf(r.place.distance_to(Vector2(r.aim.x, r.aim.y)) + 75.0, 230.0, 430.0); r.long = r.far / RUNS + LATER + 20.0; _struck = true
		for u in broods: if u.branch == r.n and u.kind != GUN and u.mode == WAIT and living(u) > 0: send_at(u, r, r.far / RUNS + BEHIND + LATER)
	elif r.waiting > b.enough and not _struck and _lean_t < BUILDS * 0.5: r.aim = _weak(r); r.aim.z = 7.0; r.long = RUSH + LATER
	else: return
	r.rush = r.long; r.since = -RUSH * 0.6; rushes += 1; went[3] += 1; rushed.append([clock, r.n, r.aim]); _try(r)

func _direct(r: Branch, dt: float) -> void:
	r.rush = maxf(r.rush - dt, 0.0); r.since += dt; r.waiting = 0; r.lead = -1
	for u in broods:
		if u.branch != r.n or living(u) == 0: continue
		r.waiting += horde.waiting(u.q); if r.lead < 0 and u.mode != IN: r.lead = u.q
	if r.lead < 0: r.forward = false; return
	var l := broods[r.lead]; r.forward = l.mode == WAIT; r.place = l.pos
	if r.rush > 0.0 or not r.forward or r.since < 3.0: return
	if r.n == heavy and holds_back and men.held[Garrison.sec_of(r.place.x)] < Garrison.LAST: _heavy(r); return
	if r.waiting > b.enough or (r.since > PATIENCE and r.waiting > b.enough * 0.4):
		r.aim = _aim(r); r.long = RUSH + (LATER if r.aim.z == 3.0 else 0.0); r.rush = r.long; r.since = -RUSH * 0.6; rushes += 1; went[int(r.aim.z)] += 1; rushed.append([clock, r.n, r.aim]); _try(r)
		for u in broods: if u.branch == r.n and u.kind != GUN and u.mode == WAIT and living(u) > 0: _send(u, r)

## A brood goes in: it starts so late that the first bugs are at the trench before it.
func _send(u: Brood, r: Branch) -> void:
	var t := _goal(u, r); u.mode = IN; u.quiet = 0.0; u.start = clock + maxf(r.long - RUSH + FIRST + BEHIND - u.pos.distance_to(t) / CHARGE, 0.5)

func send_at(u: Brood, r: Branch, secs: float) -> void: var g := _goal(u, r); u.mode = IN; u.quiet = 0.0; u.start = clock + maxf(secs - u.pos.distance_to(g) / CHARGE, 0.5)

func _goal(u: Brood, r: Branch) -> Vector2:
	if r.aim.z == 1.0 and r.rush > 0.0: return Vector2(r.aim.x, r.aim.y)
	var x := r.aim.x if r.aim.z >= 2.0 and r.rush > 0.0 else u.pos.x
	return Vector2(x, b.hold_z(x))

## Against the strongpoints there is a choice: with enough bugs the one ahead is stormed; else past it, on the side fewer guns can hit.
func _aim(r: Branch) -> Vector4:
	var k := Garrison.sec_of(r.place.x); if men.held[k] != Garrison.LAST: return _weak(r) if pins and men.held[k] < Garrison.LAST else Vector4()
	var n := Garrison.fort_of(k); var f := b.plan.forts[n]
	if r.waiting > STORM * men.men_of(Garrison.LAST, k).size(): return Vector4(f.c.x, f.c.y, 1, 0)
	var best := Vector4(); var least := 1e9
	for g: int in [n - 2, n]:
		if g < 0 or g > b.plan.forts.size() - 3: continue
		var a := b.plan.forts[g].c; var c := b.plan.forts[g + 2].c; var x := (a.x + c.x) * 0.5; var fire := 0.0
		for j in range(-6, 5): for i in range(-2, 3): fire += _bits(horde.vis[land.cell_of(Vector2(x + i * 6.0, b.plan.z_at(Garrison.LAST, x) + j * 8.0)).y * Field.GW + land.cell_of(Vector2(x + i * 6.0, 0)).x] & 127)
		fire += absf(x - r.place.x) * 0.3; if fire < least: least = fire; best = Vector4(x, 0, 2, clampf((c.x - a.x) * 0.5 - 34.0, 8.0, 40.0))
	return best

## The weakest stretch of trench near it: what earlier attacks there came to, few guns that can hit the ground before it, and ground to shoot at it from. The termagants
## and gun Warriors keep heads down there (`spit` in horde.glsl, `_marks`), then most of the others go in at that place.
func _weak(r: Branch) -> Vector4:
	var best := Vector4(); var least := 1e9
	for n in range(-8, 9):
		var x := r.place.x + n * ASIDE / 8.0; if absf(x) > 360.0: continue      # nearer the edge the guns of the front next door are missing in what it reckons
		var z := b.hold_z(x); var fire := 0.0
		for j in range(1, 10): for i in range(-2, 3): var c := land.cell_of(Vector2(x + i * 12.0, z - j * 9.0)); fire += (horde.vis[c.y * Field.GW + c.x] & 127) / 45.0
		var spots := 0; for j in range(8, 19): for i in range(-10, 11): var c := land.cell_of(Vector2(x + i * 4.0, z - j * 4.0)); var v_ := horde.vis[c.y * Field.GW + c.x]; spots += int((v_ >> 30) & 1 == 1 and (v_ & 127) <= 3)      # 32 to 76 m out: sees the men, seen by few machine guns
		var v := fire - 8.0 * minf(spots / 231.0 * 3.0, 1.0) - learns * known(x) + absf(x - r.place.x) * 0.03 + rng.randf(); if v < least: least = v; best = Vector4(x, z, 3, STRETCH)
	r.least = least; r.spot = best.x; return best

func _bits(m: int) -> int: return (m & 127) + ((m >> 30) & 1) + ((m >> 31) & 1)
func _tall(p: Vector2) -> int: var c := land.cell_of(p); return horde.tall[c.y * Field.GW + c.x]      # how many can hit a Warrior there
func _hidden(p: Vector2) -> bool: return _tall(p) == 0
func _open(l: PackedVector2Array) -> int:
	var t := 0; for p in l: t += int(_tall(p) > 0)
	return t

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
			u.mode = COME; u.pos = mid; u.path = PackedVector2Array([_shelter(mid)]); u.place = branches[u.branch].place; u.plan = 15.0; u.wants = -1.0; u.back = true      # what they have taken is cover too
			for s: Beast in of(u): s.charge = false
		return
	var r := branches[u.branch]; u.plan -= dt
	if r.lead == u.q:
		var h := men.held[Garrison.sec_of(u.pos.x)]
		if h != r.line and r.rush <= 0.0: u.plan = minf(u.plan, 1.0); r.line = h
	elif r.place.distance_to(u.place) > 30.0 and u.place != Vector2.INF and r.forward: u.plan = minf(u.plan, 2.0)
	u.bled = maxf(u.bled - 12.0 * dt, 0.0)
	if u.plan <= 0.0 and not _planned and not horde.tall.is_empty():
		_planned = true; u.runs = false
		if r.lead == u.q or r.lead < 0: _seek(u, r)
		else:
			var way := _way(u.pos, _beside(u, r)); u.wants = clock if u.wants < 0.0 else u.wants
			if u.mode == WAIT and r.rush <= 0.0 and _hidden(u.pos) and _open(way) > 4.0 + 0.3 * (clock - u.wants): u.plan = 5.0      # safe here, and the way is not
			else: u.plan = 45.0; u.place = r.place; u.path = way; u.wants = -1.0
	if u.path.is_empty():
		if u.place != Vector2.INF: u.mode = WAIT      # else it has not looked for a place yet
		return
	if u.bled > DRIVEN and not u.runs and _tall(u.pos) > 0: u.runs = true; u.bled = 0.0; u.path = PackedVector2Array([_shelter(u.pos)]); u.plan = 6.0; u.tries = []      # shot at in the open: into the nearest cover, then think again
	u.mode = COME; if mid.distance_to(u.pos) > 9.0: return      # wait for the slow ones
	var to := u.path[0] - u.pos; if to.length() < 1.0: u.path = u.path.slice(1)
	else: u.pos += to.normalized() * (SPEED if _tall(u.pos) == 0 else CHARGE) * dt      # quickly where they can be seen

## Quietest way there: the cells guns can see cost more.
func _way(from: Vector2, goal: Vector2) -> PackedVector2Array:
	var c0 := land.cell_of(Vector2(minf(from.x, goal.x) - 60, minf(from.y, goal.y) - 6)); var c1 := land.cell_of(Vector2(maxf(from.x, goal.x) + 60, maxf(from.y, goal.y) + 6))
	var v := horde.tall; var w := Field.GW
	for j in range(maxi(c0.y, 2), mini(c1.y, Land.ROWS - 3) + 1):
		for i in range(maxi(c0.x, 2), mini(c1.x, w - 3) + 1):
			var k := j * w + i; var m := v[k]; var edge := 0 if m != 0 else int(v[k - 2] != 0) + int(v[k + 2] != 0) + int(v[k - 2 * w] != 0) + int(v[k + 2 * w] != 0)      # three abreast and tall: not along the edge of cover either
			land.nav.set_point_weight_scale(Vector2i(i, j), 1.0 + (1.0 * edge if m == 0 else 10.0 + 4.0 * (m % 100) + (10.0 if m > 99 else 0.0)))
	return land.route_quiet(from, goal)

## The gun brood looks for ground step by step: a few good places, the way to each, and how much of it lies in the open.
## Where it stands may be good enough. If the way is a bad one it stays, unless its bugs are going over and draw the fire, or it has waited long.
func _seek(u: Brood, r: Branch) -> void:
	if u.tries.is_empty(): u.tries = _grounds(r, u); u.worth = -1e9; u.found = PackedVector2Array(); u.wants = clock if u.wants < 0.0 else u.wants
	if u.tries.is_empty(): u.plan = 10.0; return
	var e: Array = u.tries.pop_front(); var way := _way(u.pos, e[1]); var v: float = e[0] - 2.0 * _open(way) - 0.02 * way.size()
	if way.size() > 0 and v > u.worth: u.worth = v; u.found = way
	if not u.tries.is_empty(): u.plan = 0.1; return
	if u.mode == WAIT:
		var here := _value(u.pos, r) - (0.0 if _tall(u.pos) == 0 else 30.0)
		if here > u.worth - 8.0: u.plan = 20.0; u.wants = -1.0; return
		if r.rush <= 0.0 and _open(u.found) > 4.0 + 0.3 * (clock - u.wants): u.plan = 4.0; return
	u.path = u.found; u.plan = 45.0; u.wants = -1.0; u.place = r.place

## What a place is worth to gather at: hidden all round, 40 to 190 m from the men, with an edge close by to shoot from that shows a Warrior to few guns and hides his bugs.
func _value(p: Vector2, r: Branch) -> float:
	var d := b.hold_z(p.x) - p.y; if d < 38.0 or p.y < -458.0: return -1e3
	var c := land.cell_of(p); var hid := 0; var edge := 0; var w := Field.GW; if c.x < PEEK or c.x >= w - PEEK or c.y < PEEK or c.y >= Land.ROWS - PEEK: return -1e3
	for j in range(-2, 3): for i in range(-2, 3): hid += int(horde.tall[(c.y + j) * w + c.x + i] == 0)
	for j in range(-6, 7, 2): for i in range(-6, 7, 2): var k := (c.y + j) * w + c.x + i; var t := horde.tall[k] % 100; edge += int(t > 0 and t < 5 and horde.vis[k] == 0)
	return hid * 1.6 + 4.0 * mini(edge, 5) - absf(p.x - r.home) * 0.10 - maxf(d - 60.0, 0.0) * 0.10 - (0.0 if horde.tall[c.y * w + c.x] == 0 else 40.0)

func _grounds(r: Branch, u: Brood) -> Array:
	var all := []; for x in range(int(r.home) - 70, int(r.home) + 71, 5): for d in range(44, 191, 6): var p := Vector2(x, b.hold_z(x) - d); var v := _value(p, r) - p.distance_to(u.pos) * 0.03; if v > 0.0: all.append([v, p])
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0]); var some := []
	for e: Array in all:
		if some.all(func(o: Array) -> bool: return (o[1] as Vector2).distance_to(e[1]) > 18.0): some.append(e)
		if some.size() == 4: break
	return some if not some.is_empty() else [[0.0, Vector2(r.home, maxf(b.hold_z(r.home) - 120.0, -455.0))]]

func _shelter(p: Vector2) -> Vector2:
	var best := p; var least := 1e9
	for j in range(-24, 25, 2): for i in range(-24, 25, 2): var q := p + Vector2(i, j); var d := q.distance_to(p) + (2.0 if j > 0 else 0.0); if d < least and _hidden(q) and _hidden(q + Vector2(2, 0)) and _hidden(q - Vector2(2, 0)): least = d; best = q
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
	if s.kind == GUN and u.mode == WAIT:
		to = _duel(s, u) - s.pos; if to.length() < 0.5: to = Vector2.ZERO
		if s.act == 2 and s.prey >= 0: face = Vector2(men.pos[s.prey].x, men.pos[s.prey].z) - s.pos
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

func muzzle(s: Beast) -> Vector3: return Vector3(s.pos.x, s.y + 2.5, s.pos.y) + Vector3(sin(s.yaw), 0, cos(s.yaw)) * 1.5

## In cover, up to an edge, a salvo or two, and back again; at once if he is hit hard there. The next time from another spot. While his bugs are going over he keeps at it.
func _duel(s: Beast, u: Brood) -> Vector2:
	if s.den_of != u.pos: s.den_of = u.pos; s.den = _den(s, u); s.act = 0; s.until = clock + rng.randf_range(0.5, 3.0)
	var rush := branches[u.branch].rush > 0.0
	match s.act:
		0:
			if clock < s.until or s.pos.distance_to(s.den) > 2.0: return s.den
			s.nest = _nest(s)
			if s.nest == Vector2.INF: s.until = clock + rng.randf_range(2.0, 5.0)
			else: s.act = 1; s.hp0 = s.hp; s.until = clock + 6.0; s.bursts = 4 if rush else 1 + rng.randi() % 2; s.left = 0; s.cool = 0.0
			return s.den
		1:
			if s.pos.distance_to(s.nest) < 0.9: s.act = 2; s.cool = 0.4
			elif clock > s.until or s.hp0 - s.hp > FLINCH: _back(s, rush)
		2:
			if s.bursts <= 0 or s.hp0 - s.hp > FLINCH: _back(s, rush)
			else: _shoot(s)
	return s.nest if s.act > 0 else s.den

func _back(s: Beast, rush: bool) -> void: s.act = 0; s.left = 0; s.until = clock + rng.randf_range(1.0, 2.5) * (1.0 if rush else 2.2) * (2.0 if s.hp0 - s.hp > FLINCH else 1.0)

## His own place in cover, near where the brood stands and not on top of the others.
func _den(s: Beast, u: Brood) -> Vector2:
	var want := u.pos + _slot(s, Vector2(0, 1)); var best := want; var least := 1e9
	for j in range(-8, 9, 2):
		for i in range(-8, 9, 2):
			var p := want + Vector2(i, j); var v := p.distance_to(want) + (0.0 if _hidden(p) else 40.0)
			for e: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]: v += 0.0 if _hidden(p + e) else 4.0      # not right at the edge: he steps up to it
			for o: Beast in of(u): if o != s and o.alive and o.den_of == u.pos and o.den.distance_to(p) < 2.8: v += 12.0
			if v < least: least = v; best = p
	return best

## An edge near his cover from which he sees somebody worth a shot, while few guns can see him and the ground hides him to the waist.
func _nest(s: Beast) -> Vector2:
	var c := land.cell_of(s.den); var all := []
	for j in range(-PEEK, PEEK + 1):
		for i in range(-PEEK, PEEK + 1):
			var k := clampi(c.y + j, 0, Land.ROWS - 1) * Field.GW + clampi(c.x + i, 0, Field.GW - 1); var t := horde.tall[k]; if t == 0 or horde.vis[k] != 0 or t % 100 > 6: continue
			var p := Vector2(c + Vector2i(i, j)) * 2.0 + Vector2(-449, -499); var v := absf(p.distance_to(s.den) - 6.0) + 1.5 * (t % 100) + rng.randf() * 7.0; if p.distance_to(s.nest) < 3.0: v += 8.0
			for n in SIZE: var o := beasts[s.brood * SIZE + n]; if o != s and o.alive and o.act > 0 and o.nest.distance_to(p) < 3.0: v += 20.0
			all.append([v, p])
	if all.is_empty(): return Vector2.INF
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0]); var marks := _marks(s)
	for e: Array in all.slice(0, 5): for i: int in marks: if _clear(e[1], land.ground(e[1].x, e[1].y), i): s.prey = i; return e[1]
	return Vector2.INF

func _shoot(s: Beast) -> void:
	if s.cool > 0.0: return
	if s.left <= 0:
		s.cool = 0.5
		if s.prey < 0 or not _sees(s, s.prey) or rng.randf() < 0.3:
			s.prey = -1; for i: int in _marks(s): if _sees(s, i): s.prey = i; break
		if s.prey < 0: s.bursts -= 1; return
		s.left = SALVO
	if s.prey < 0 or (men.state[s.prey] != Garrison.POST and men.state[s.prey] != Garrison.GO): s.left = 0; s.prey = -1; return
	s.left -= 1; s.cool = 0.28 if s.left > 0 else rng.randf_range(0.9, 1.5)
	if s.left == 0: s.bursts -= 1
	var o := muzzle(s); var i := s.prey; var to := men.pos[i] + Vector3(0, 1.2, 0); var far := o.distance_to(to); s.shot = clock; did["shots"] += 1
	if rng.randf() < lerpf(AIM[0], AIM[1], clampf((far - 40.0) / (SHOT_FAR - 40.0), 0.0, 1.0)) * (0.67 if men.ducks[i] > clock else 1.0):
		var t := far / FLY; _air.append([clock + t, i, to, true]); b.spit(o, to, t); return
	var side := rng.randfn(0.0, WIDE); var up := rng.randfn(0.15 * WIDE, 0.5 * WIDE); var d := (to - o) / far; d = (d + d.cross(Vector3.UP).normalized() * side + Vector3.UP * up).normalized()      # into the ground short of him, into the edge of the trench, or over his head
	var end := men.reach(o, d, 240.0); var at := o + d * end; _air.append([clock + end / FLY, i, at, false, end < 239.0, far * Vector2(side, up).length()]); b.spit(o, at, end / FLY)

func _sees(s: Beast, i: int) -> bool: return _clear(s.pos, s.y, i)
func _clear(p: Vector2, y: float, i: int) -> bool:
	if men.state[i] != Garrison.POST: return false
	var m := men.pos[i]; return Vector2(m.x, m.z).distance_to(p) < SHOT_FAR and land.sees(Vector3(p.x, y + 2.6, p.y), m + Vector3(0, 1.4, 0))

## Whoever does the most harm: machine gunners first, then riflemen. The five worth most, in order.
func _marks(s: Beast) -> Array:
	var near_ := []; var r := branches[broods[s.brood].branch]; var at := r.aim if r.rush > 0.0 and (r.aim.z == 3.0 or r.aim.z == 5.0 or r.aim.z == 7.0) else Vector4()
	for p in men.posts:
		if p.man < 0 or men.state[p.man] != Garrison.POST or (p.gun < 0 and rng.randf() > 0.12): continue
		var d := Vector2(p.at.x, p.at.z).distance_to(s.pos); if d < SHOT_FAR: near_.append([d * (0.45 if p.gun >= 0 else 1.0) * (0.3 if absf(p.at.x - at.x) < at.w else 1.0) * rng.randf_range(0.7, 1.3), p.man])
	near_.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0]); return near_.slice(0, 5).map(func(e: Array) -> int: return e[1])

func _land() -> void:
	for k in range(_air.size() - 1, -1, -1):
		var a: Array = _air[k]; if clock < a[0]: continue
		_air.remove_at(k); var i: int = a[1]; var at: Vector3 = a[2]
		if a[3] or a[4]: b.splash(at); did["times pinned"] += men.duck(at, PIN_R, PIN)
		if not a[3] and a[5] < 3.0: did["times pinned"] += men.duck(men.pos[i], 1.5, PIN * 0.6)      # that one went close past him
		if a[3] and men.state[i] == Garrison.POST and men.pos[i].distance_to(at) < 2.5: var g := men.gun_of(i); if men.hurt(i, SHOT_HURTS): did["men shot"] += 1; did["crews shot"] += int(g >= 0)
