class_name Mind extends RefCounted
## How one group of Warriors decides. It works from what its bugs have seen and what has shot at them, never from what is really there.
## 1 notice   2 weigh each thing that can kill bugs: what would everything that is left cost us if this one were gone?   3 compare the ways to
## silence it, and from where   4 keep at it until it is silent, or it costs far more than thought   5 ask again.
## Costs are counted in small bugs. Every guess is logged beside what really happened, and the next guesses are corrected by it.

enum Way {RUSH, PIN, BEAST, ALL}
const ALL := 9                   # instead of one threat: everything there is, at once
const NAMES := ["rush it", "keep heads down first, then rush", "send the carnifex, the rest behind it", "everybody, along the whole trench"]
enum {MOVE, GATHER, ATTACK, REST}
const REACH := 78.0              # m the group's synapse reaches: the width of the field from its middle
const PACE := 6.0                # m/s the Warriors walk
const RUN := 7.0                 # m/s a bug runs, about
const BEAST_PACE := 5.8          # m/s a carnifex makes on the whole way, about
const SPREAD := 40.0             # m more the hindmost have to run than those round the Warriors
const JOIN := 0.45               # of the bugs it leads are close enough to go in with a rush
const CLEAR := 2.6              # s one carnifex needs for each man in a trench
const WAVE := [Vector2(0, 0), Vector2(26, 0), Vector2(-26, 0), Vector2(14, -22), Vector2(-14, -22), Vector2(0, 12)]      # m: where a rush sets out from, round the Warriors
const HARM := [13.0, 0.4, 0.75 * Watch.LAS_HITS / Watch.LAS_EVERY]      # machine gun rounds a second, or what they are worth, that a carnifex in the open takes
const HERE := PLACES
const PLACES := 14
const CELL := 4.0
const NX := 32                   # cells of the table of what is seen from where
const NZ := 78
const X0 := -64.0
const Z0 := -400.0
const WORTH := 350.0             # small bugs a carnifex is worth. Ours
const FEAR := 25.0               # bugs a second in the open is worth to the group itself. Ours
const RATE := [30.0, 13.0, 0.3]   # bugs a second it expects to lose to a machine gun, a squad of riflemen, a lascannon, until it knows better
const KEPT_LOW := 0.45           # of its fire is left when termagants shoot at it first; the real battle's rule comes to 0.5 to 0.25
const FIRST := 14.0              # s they get for that (LATER in horde.glsl)
const LEAD := 3.5                # s a carnifex starts before the bugs behind it

class Plan:
	var on := -1; var way := 0; var place := 0; var bugs := 0.0; var secs := 0.0; var lost := 0.0; var total := 0.0; var wait := 0.0; var luck := 0.0; var fit := 0.0      # luck: how likely a carnifex gets there alive; fit: how many whole ones that comes to

var f: Trial
var land: TrialLand
var watch: Watch
var known := {}                  # threat -> when it was noticed
var places: Array[Vector2] = []
var plan: Plan
var stage := MOVE
var since := 0.0                 # s in this stage
var pos := Vector2.ZERO          # where the group is, or was
var path := PackedVector2Array()
var trust := 1.3                 # what the losses were, against what was thought
var tough := {}                  # threat -> how many more bugs than thought it takes
var log: Array = []              # one line for each attack
var bleed := 30.0                # bugs a second that die while the group only waits: what a second costs
var flow := 0.0                  # bugs a second that join
var clock := 0.0
var rng := RandomNumberGenerator.new()
var _low := []                   # per threat: cells in which it can hit a bug
var _tall := []                  # and a big creature
var _think := 0.0
var _look := 0.0
var _sent := 0
var _dead0 := 0
var _was := 0.0
var _from := Vector2.ZERO
var _gone := 0
var _said := -1
var _at := 0.0
var _spent := 0.0
var _due := 0.0                  # s by which it should be over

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
	# places to gather: low ground, apart from each other, out of the riflemen's reach or hidden from it
	var all := []
	for x in range(-48, 49, 6): for z in range(int(TrialLand.TRENCH) - 165, int(TrialLand.TRENCH) - 36, 6):
		var g := land.ground(x, z); var up := 0.0; for e: Vector2 in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]: up += land.ground(x + e.x, z + e.y) - g
		var seen := 0; for t in watch.threats: if t.kind != Watch.LAS: seen += _tall[t.n][_c(Vector2(x, z))]      # the shape of the ground against the trench, which is in plain view
		all.append([up * 0.6 - 3.0 * seen, Vector2(x, z)])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in all: if places.size() < PLACES and places.all(func(p: Vector2) -> bool: return p.distance_to(e[1]) > 19.0): places.append(e[1])

func _c(p: Vector2) -> int: return clampi(int((p.y - Z0) / CELL), 0, NZ - 1) * NX + clampi(int((p.x - X0) / CELL), 0, NX - 1)
func led() -> int: return f.horde.led(0)
func here(t: int) -> bool: return watch.threats[t].men > 0

# --- 1 notice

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
func _learn(t: int) -> void: known[t] = clock; _think = 0.0 if stage != ATTACK else _think

# --- 2 and 3 weigh

func _seen(table: PackedByteArray, a: Vector2, b: Vector2) -> float:      # m of the way that lie in its sight
	var l := a.distance_to(b); var n := maxi(int(l / 4.0), 1); var s := 0; for k in n: s += table[_c(a.lerp(b, (k + 0.5) / n))]
	return s * l / n
func place(p: int) -> Vector2: return pos if p == HERE else places[p]      # or at once, from where it is
var _ways := {}                  # place, threat aimed at -> m in the sight of each threat, low and tall
func _way(p: int, on: int) -> Array:
	var k := p * 100 + on; if _ways.has(k): return _ways[k]
	var from := place(p); var g := Vector2(watch.threats[on].pos.x, watch.threats[on].pos.z); var r := [[], [], maxf(from.distance_to(g), 1.0)]
	for t in watch.threats:
		var m := 0.0; for e: Vector2 in WAVE: m += _seen(_low[t.n], Vector2(clampf(from.x + e.x, -57.0, 57.0), from.y + e.y), g)
		r[0].append(m / WAVE.size()); r[1].append(0.5 * _seen(_tall[t.n], from + Vector2(8, 0), g) + 0.5 * _seen(_tall[t.n], from - Vector2(8, 0), g))
	_ways[k] = r; return r

func _men_at(t: int) -> int: return watch.threats[t].men
func _strength(t: int) -> float: var w := watch.threats[t]; return RATE[w.kind] * (float(w.men) / maxi(w.born, 1) if w.kind == Watch.SQUAD else 1.0)

## What it would cost to silence one threat while these are still there.
func _cost(on: int, left: Array, way: int, p: int, ahead := false) -> Plan:
	if on == ALL: return _storm(left, p, ahead)
	var r := _way(p, on); var o := Plan.new(); o.on = on; o.way = way; o.place = p; var goal := watch.threats[on].pos; var men := 0; var all := 0
	for t: int in left: var q := watch.threats[t].pos; if absf(q.x - goal.x) < 16.0 and absf(q.z - goal.z) < 12.0: men += mini(watch.threats[t].men, 6); all += watch.threats[t].men
	var need: float = (40.0 + 10.0 * men) * tough.get(on, 1.0); var loss := 0.0; var beast := way == Way.BEAST; var body := 0.0
	if beast:
		for b in f.ready_beasts(): body += b.hp
		if body <= 0.0: return null
	var share := 0.5 if beast else 1.0; var harm := 0.0
	for t: int in left:
		var w := watch.threats[t]; var rate := _strength(t) * share; if way == Way.PIN and Vector2(w.pos.x - goal.x, w.pos.z - goal.z).length() < 17.0: rate *= KEPT_LOW
		loss += rate * r[0][t] / RUN * (r[2] + SPREAD) / r[2]
		if beast: harm += (r[1][t] / BEAST_PACE + (0.0 if ahead or p == HERE else _seen(_tall[t], pos, places[p]) / PACE)) * HARM[w.kind]      # rounds a second that go into him
	loss *= trust; var walk := 0.0 if ahead else pos.distance_to(place(p)) / PACE; var run: float = (r[2] + SPREAD) / RUN; var pay := bleed * _share(left); loss = maxf(loss, pay * run); o.lost = loss
	if way == Way.PIN: loss += 0.12 * loss + 8.0
	if beast: need *= 0.4; o.fit = maxf(body - harm, 0.0) / Trial.HP[3]; o.luck = clampf((body - harm) / (0.4 * Trial.HP[3]), 0.0, 1.0); loss += WORTH * minf(harm, body) / Trial.HP[3]; need += (1.0 - o.luck) * 300.0
	var clear := all * CLEAR / (o.fit + 1.5); o.lost += 0.5 * pay * clear; loss += 0.5 * pay * clear      # the rest goes on shooting while they are at it
	o.bugs = (o.lost + need) * (1.0 - 0.9 * o.luck if beast else 1.0); var have := JOIN * led() if not ahead else 80.0 + JOIN * flow * 20.0
	o.wait = maxf(o.bugs - have - JOIN * flow * walk, 0.0) / (JOIN * maxf(flow, 0.35 * f.inflow))
	if beast and o.wait > 0.5:      # standing about in view is no better than walking in view
		for t: int in left: harm += _tall[t][_c(place(p))] * o.wait * HARM[watch.threats[t].kind]
		o.fit = maxf(body - harm, 0.0) / Trial.HP[3]; o.luck = clampf((body - harm) / (0.4 * Trial.HP[3]), 0.0, 1.0); loss += WORTH * minf(harm, body) / Trial.HP[3]
	o.secs = walk + o.wait + clear + r[2] / RUN + (FIRST if way == Way.PIN else LEAD if beast else 0.0)
	var bare := 0.0; for t: int in left: bare += float(_tall[t][_c(place(p))]) * (3.0 if watch.threats[t].kind == Watch.LAS else 1.0)      # not a place to stand about in
	o.total = loss + need * 0.3 + (o.secs - run - clear) * pay + bare * FEAR * (0.3 + 0.1 * minf(o.wait + walk, 20.0)); return o

## What it would cost to go over the top with everybody: under all the fire at once, but only one time.
func _storm(left: Array, p: int, ahead: bool) -> Plan:
	if left.is_empty(): return null
	var o := Plan.new(); o.on = ALL; o.way = Way.ALL; o.place = p; var body := 0.0; var there := 0.0; for b in f.ready_beasts(): body += b.hp
	for b in f.bodies: if b.kind == 3 and b.alive and not b.waits: there += b.hp / Trial.HP[3]      # one that is in the trench already
	var n := float(left.size()); var run := 0.0; var loss := 0.0; var harm := 0.0; var men := 0; var need := 0.0
	for on: int in left:
		var r := _way(p, on); run += (r[2] + SPREAD) / RUN / n; men += _men_at(on); need += (15.0 + 10.0 * _men_at(on)) * tough.get(ALL, 1.0)
		for t: int in left: loss += _strength(t) * r[0][t] / RUN * (r[2] + SPREAD) / r[2] / n; harm += r[1][t] / BEAST_PACE * HARM[watch.threats[t].kind] / n
	var pay := bleed * _share(left); var walk := 0.0 if ahead else pos.distance_to(place(p)) / PACE
	if not ahead and p != HERE: for t: int in left: harm += _seen(_tall[t], pos, places[p]) / PACE * HARM[watch.threats[t].kind]
	loss = maxf(loss * trust, pay * run); var have: float = 0.8 * (led() if not ahead else 80.0 + flow * 20.0)
	for k in 2:      # how long they stand about depends on how many it takes, and what is left of the carnifexes on that
		o.fit = maxf(body - harm, 0.0) / Trial.HP[3] + there; o.luck = clampf((body - harm) / (0.4 * Trial.HP[3]) + there, 0.0, 1.0); var clear := men * CLEAR / (o.fit + 1.5)
		o.lost = loss + 0.5 * pay * clear; o.bugs = loss + need * (1.0 - 0.6 * o.luck); o.wait = maxf(o.bugs - have - 0.8 * flow * walk, 0.0) / (0.8 * maxf(flow, 0.35 * f.inflow))
		if k == 0: for t: int in left: harm += _tall[t][_c(place(p))] * o.wait * HARM[watch.threats[t].kind]
	o.secs = walk + o.wait + run; var bare := 0.0; for t: int in left: bare += float(_tall[t][_c(place(p))]) * (3.0 if watch.threats[t].kind == Watch.LAS else 1.0)
	o.total = o.lost + WORTH * minf(harm, body) / Trial.HP[3] + need * 0.3 + (o.secs - run) * pay + bare * FEAR * (0.3 + 0.1 * minf(o.wait + walk, 20.0)); return o

## How much of all the fire it knows of is left.
func _share(left: Array) -> float:
	var all := 0.01; var some := 0.0; for t: int in known: if here(t): all += _strength(t)
	for t: int in left: some += _strength(t)
	return some / all

func _best(on: int, left: Array, ahead := false) -> Plan:
	var b: Plan
	for p in PLACES + int(not ahead): for w: int in (1 if on == ALL else 3): var o := _cost(on, left, w, p, ahead); if o and (b == null or o.total < b.total): b = o
	return b

func table() -> void:      # tests: from where what lies how long in whose sight
	for p in places.size(): print("PLACE %d %s " % [p, places[p]], range(watch.threats.size()).map(func(on: int) -> String: return "%d:%d" % [_way(p, on)[2], _way(p, on)[0].slice(0, 4).reduce(func(a: float, b: float) -> float: return a + b)]))

## One look ahead: this one now, and then all the others without it.
func weigh() -> Array:
	var left := known.keys().filter(here); var all := []; for t: int in 9: _ways.erase(HERE * 100 + t)
	for t: int in left:
		var first := _best(t, left)
		var rest := left.filter(func(u: int) -> bool: return u != t); var after := 0.0; for u: int in rest:
			var c := _best(u, rest, true).total; var e := watch.threats[u].pos - watch.threats[t].pos
			if first.fit > 0.0: c = lerpf(c, minf(c, (e.length() / 3.0 + _men_at(u) * CLEAR) / first.fit * bleed * _share(rest)), first.luck)      # those that get in go on to the next by themselves, faster if there are more
			after += c
		if not rest.is_empty(): after = minf(after, _best(ALL, rest, true).total)      # or the rest in one go
		all.append([first.total + after, first])
	if left.size() > 1: var s := _best(ALL, left); all.append([s.total, s])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); return all

func _choose() -> void:
	var all := weigh(); if all.is_empty(): return
	var b: Plan = all[0][1]
	if plan and (plan.on == ALL or here(plan.on)):      # not every new number is a reason to turn round
		for e: Array in all: if e[1].on == plan.on and e[0] < all[0][0] * 1.25: b = e[1]; break
		if b.on == plan.on and b.place != plan.place: var same := _cost(plan.on, known.keys().filter(here), b.way, plan.place); if same and same.total < b.total * 1.3: b = same
	var moved := plan == null or b.place != plan.place; plan = b
	if b.place == HERE: path = PackedVector2Array()
	elif moved: _go(places[b.place])
	if f.talk and int(clock / 6.0) != _said: _said = int(clock / 6.0); print("WEIGH %.0f known %s  " % [clock, known.keys()], all.map(func(e: Array) -> String: var o: Plan = e[1]; return "%d:%s@%d all %d this %d lost %d fit %.1f" % [o.on, "RPBA"[o.way], o.place, e[0], o.total, o.lost, o.fit]))
	if f.talk: print("MIND %.0f [%s %s %d] %s from %s with %d of %d, lost %.0f, %.0f s, bleeds %.0f" % [clock, pos, f.middle(), path.size(), tell(), "HERE" if b.place == HERE else str(b.place), led(), b.bugs, b.lost, b.secs, bleed])

# --- 4 commit

func _go(to: Vector2) -> void: _weights(); path = land.route_quiet(pos, to); stage = MOVE; since = 0.0
func _weights() -> void:
	var r := land.nav.region; var left := known.keys().filter(here)
	for j in range(r.position.y, r.end.y): for i in range(r.position.x, r.end.x):
		var c := _c(Vector2(i * 2.0 - 449.0, j * 2.0 - 499.0)); var v := 1.0; for t: int in left: v += 6.0 * _tall[t][c]
		land.nav.set_point_weight_scale(Vector2i(i, j), v)

func _launch() -> void:
	stage = ATTACK; since = 0.0; _from = pos; _sent = led(); _dead0 = _killed(); _at = clock; _spent = 0.0; var now := _cost(plan.on, known.keys().filter(here), plan.way, plan.place); plan.lost = now.lost; _due = (now.secs - now.wait) * 1.3
	if plan.way == Way.BEAST: for b in f.ready_beasts(): b.goal = plan.on; b.waits = false; b.began = b.hp
	if plan.way == Way.ALL:
		var free := known.keys().filter(here)
		for b in f.ready_beasts():      # each at something else
			free.sort_custom(func(u: int, v: int) -> bool: return b.pos.distance_to(Vector2(watch.threats[u].pos.x, watch.threats[u].pos.z)) < b.pos.distance_to(Vector2(watch.threats[v].pos.x, watch.threats[v].pos.z)))
			b.goal = free.pop_front() if free else -1; b.waits = false; b.began = b.hp
func all_out() -> bool: return stage == ATTACK and plan != null and plan.way == Way.ALL
func _killed() -> int: var w := f.horde.why(); return w[4] + w[5] + w[6]

func _over(how: String) -> void:
	var lost := _killed() - _dead0; log.append([snappedf(_at, 0.1), plan.on, plan.way, plan.place, _sent, roundi(plan.lost), lost, snappedf(plan.secs, 1), snappedf(clock - _at, 0.1), how, known.keys().filter(here).size()])
	if since > 4.0 and not f.bodies.any(func(b: Trial.Body) -> bool: return b.kind == 3 and b.alive and not b.waits): trust = clampf(lerpf(trust, trust * float(lost + 10) / (plan.lost + 10.0), 0.4), 0.8, 3.0)
	if how != "silent": tough[plan.on] = tough.get(plan.on, 1.0) * 1.5
	if f.talk: print("MIND %.0f over: %s, lost %d of %d thought, trust %.2f" % [clock, how, lost, plan.lost, trust])
	stage = REST; since = 0.0; plan = null; path = PackedVector2Array()

func step(dt: float) -> void:
	clock += dt; since += dt; var hz := f.horde; hz.nodes[0] = Vector4(); hz.going[0] = 0.0; hz.want[0] = Vector4()
	if f.leaders() == 0: return
	hz.nodes[0] = Vector4(pos.x, pos.y, REACH, 1); _notice(dt)
	var k := f.horde.killed(); if stage != ATTACK and k > 200: bleed = lerpf(bleed, (k - _gone) / dt, 1.0 - exp(-dt / 8.0))
	_gone = k
	if stage != ATTACK: flow = lerpf(flow, clampf((led() - _was) / dt, 0.0, 3.0 * f.inflow), 1.0 - exp(-dt / 6.0))
	_was = led()
	if all_out():
		var live := known.keys().filter(here); hz.going[0] = since; hz.want[0] = Vector4(0, TrialLand.TRENCH, 0, 0)
		if live.is_empty(): _over("silent"); return
		var coming := 0; for t: int in live: coming += _near(Vector2(watch.threats[t].pos.x, watch.threats[t].pos.z), 30.0)
		_spent = 0.0 if coming > 25 or f.bodies.any(func(b: Trial.Body) -> bool: return b.kind == 3 and b.alive and not b.waits) else _spent + dt
		if since > absf(_from.y - TrialLand.TRENCH) / RUN + SPREAD / RUN + 5.0 and _spent > 4.0: _over("beaten back")
		return
	if stage == ATTACK:
		var t := watch.threats[plan.on]; var start := since - (LEAD if plan.way == Way.BEAST else 0.0); var lost := _killed() - _dead0
		if start > 0.0: hz.going[0] = start; hz.want[0] = Vector4(t.pos.x, t.pos.z, 9 if plan.way == Way.PIN else 8, 11.0 if t.kind == Watch.SQUAD else 5.0)
		if t.men == 0: _over("silent"); return
		var b := f.beast(plan.on); var fighting := plan.way == Way.BEAST and b != null
		var close := _near(Vector2(t.pos.x, t.pos.z), 14.0); var coming := _near(Vector2(t.pos.x, t.pos.z), 40.0); _spent = 0.0 if coming > 25 or fighting else _spent + dt
		var there := _from.distance_to(Vector2(t.pos.x, t.pos.z)) / RUN + (FIRST if plan.way == Way.PIN else 0.0) + SPREAD / RUN + 5.0
		if start > there and clock - _at > _due and lost > plan.lost * 2.0 + 60.0: _over("too dear")
		elif start > there and close < 8 and coming < 60 and not fighting and lost > plan.lost * 2.0 + 60.0: _over("too dear")      # by now somebody should have got there
		elif start > there and _spent > 4.0: _over("beaten back")
		return
	var left := known.keys().filter(here); _think -= dt
	if left.is_empty(): _feel(); _walk(dt); return
	if _think <= 0.0 and hz.led(0) > 0: _think = 3.0; _choose()
	if plan == null: _walk(dt); return
	if _walk(dt): return
	if stage != GATHER: stage = GATHER; since = 0.0
	if (0.8 if plan.on == ALL else JOIN) * led() >= plan.bugs or (since > plan.wait * 1.5 + 8.0 and flow < 1.0 and led() > 25): _launch()

## Nothing is known: the bugs run at the trench and find out. When nobody is left in it, the group goes on to the rear.
func _feel() -> void:
	if stage == ATTACK: return
	f.horde.going[0] = 0.0
	if path.is_empty() and watch.alive() > 0 and known.size() > 0 and pos.y < TrialLand.TRENCH - 6.0: path = land.route_quiet(pos, Vector2(clampf(pos.x, -45, 45), TrialLand.TRENCH - 5.0)); stage = MOVE
	elif known.is_empty() and path.is_empty() and pos.y < -330.0: _go(places.reduce(func(a: Vector2, b: Vector2) -> Vector2: return a if a.y < b.y else b)) 
	if known.is_empty() and path.is_empty() and led() > 40: f.horde.going[0] = 5.0 + since; f.horde.want[0] = Vector4(pos.x, land.trench(pos.x), 8, 14.0)

func _near(p: Vector2, r: float) -> int:
	var n := 0; var b := Horde.CW * Horde.CH; if f.horde.coarse.is_empty(): return 0
	for j in range(int((p.y - r + 500.0) / 8.0), int((p.y + r + 500.0) / 8.0) + 1): for i in range(int((p.x - r + 450.0) / 8.0), int((p.x + r + 450.0) / 8.0) + 1): n += f.horde.coarse[b + j * Horde.CW + i]
	return n

func _walk(dt: float) -> bool:
	if path.is_empty(): return false
	if f.middle().distance_to(pos) > 9.0: return true
	var e := path[0] - pos; if e.length() < 1.0: path = path.slice(1)
	else: pos += e.normalized() * PACE * dt
	return true

func tell() -> String:
	if f.leaders() == 0: return "The Warriors are dead. Nobody leads the bugs any more."
	if plan == null: return "Looking for what can hurt them"
	if plan.on == ALL: return "%s everything at once: %s" % [["Going to where they set out for", "Gathering for", "Attacking", "Next"][stage], NAMES[Way.ALL]]
	var t := watch.threats[plan.on]; var side := "on the left" if t.pos.x < -20.0 else "on the right" if t.pos.x > 20.0 else "in the middle"
	return "%s: the %s %s. How: %s" % [["Going to", "Gathering for", "Attacking", "Next"][stage], ["machine gun", "riflemen", "lascannon"][t.kind], side, NAMES[plan.way]]
