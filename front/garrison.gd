class_name Garrison extends RefCounted
## The men on the new ground, and the officers who move them. The front is cut into 12 sectors; each decides for itself:
## hold, fall back through the link trenches, call reserves, go forward again.
## Officers only know what men can see: bugs in or beside a trench. All numbers are ours: first guesses.

const MAX := Horde.MEN
const LINES := Defence.LINES
const LAST := LINES - 1
const FULL := 1000              # men the front is kept up to
const START := [22, 14, 11, 8, 6]   # men a sector has on each line at the start: 22 on 73 m of front trench, as in the side-by-side test
const SECS := 12
const TOUGH := 10.0             # blows a man takes; 4 a second at most
const WALK := 3.2               # m/s through a trench
const RUN := 5.0                # falling back or going forward. A bug does 6-8
const RIFLE_EVERY := 0.7
const RIFLE_RANGE := 110.0
const GUN_RATE := 30.0
const GUN_TURN := 0.8
const GUN_SPREAD := 0.008
const PUNCH := 1.5
const NEED := [22, 20, 18, 16, 12]      # men a sector wants on each line while that line is the one that holds
const BREAK := 0.35             # share of them left when it falls back
const SWAMP := 3                # bugs per man in and beside the trench: more than that for 1.5 s and they leave while they can
const STAY := 6.0               # s the rear guard, one man in four, holds on after the order
const QUIET := 16               # a trench with fewer bugs than this can be taken back
const REST := 18.0              # s after losing a trench before anyone tries
const FRESH := 11.0             # s between new squads of ten from the rear
enum {NONE, POST, GO}
enum {HOLD, BACK, FORWARD}

class Post:
	var at: Vector3; var line: int; var sec: int; var idx: int; var gun := -1; var man := -1; var rest := false

var battle: Battle
var land: Land
var plan: Defence
var posts: Array[Post] = []
var by: Array = []               # by[line][sector] = posts there, resting places left out
var rests: Array[Post] = []
var held := PackedInt32Array()   # line each sector holds, LINES = broken through
var fell := PackedFloat32Array() # when it last gave one up
var push := PackedFloat32Array() # when a counterattack started, -1 = none
var swamped := PackedInt32Array()
var asked := PackedFloat32Array()
var pos := PackedVector3Array()
var hp := PackedFloat32Array()
var state := PackedByteArray()
var why := PackedByteArray()
var post := PackedInt32Array()
var took := PackedInt32Array()
var owed := PackedFloat32Array()
var cool := PackedFloat32Array()
var wait := PackedFloat32Array()
var walked := PackedFloat32Array()
var way: Array[PackedVector2Array] = []
var yaw := PackedFloat32Array()
var gun_yaw := PackedFloat32Array()
var gun_want := PackedFloat32Array()
var gun_cool := PackedFloat32Array()
var crewed := PackedByteArray()
var bugs := []                   # bugs[line][sector]: in and beside that trench
var _cells := []
var _join: Array = []            # per link: from line, point on it, point on the next
var rng := RandomNumberGenerator.new()
var clock := 0.0
var tick := 0.0
var fresh := FRESH
var lost_men := 0
var log: Array = []              # [time, what, sector, line]
var blocks: Array = []           # [line, x] where a trench is blocked beside a lost sector

static func sec_of(x: float) -> int: return clampi(int((x + Defence.HALF) / (Defence.HALF * 2.0) * SECS), 0, SECS - 1)
static func mid(k: int) -> float: return -Defence.HALF + (k + 0.5) * Defence.HALF * 2.0 / SECS

func setup(b: Battle, l: Land, p: Defence) -> void:
	battle = b; land = l; plan = p; rng.seed = 99
	held.resize(SECS); fell.resize(SECS); push.resize(SECS); asked.resize(SECS); swamped.resize(SECS); fell.fill(-99.0); push.fill(-1.0); asked.fill(-99.0)
	for a: Variant in [pos, hp, state, why, post, took, owed, cool, wait, walked, yaw]: a.resize(MAX)
	post.fill(-1); way.resize(MAX)
	for g in plan.guns: gun_yaw.append(g.yaw); gun_want.append(g.yaw); gun_cool.append(0.0); crewed.append(0)
	for i in LINES:
		by.append([]); bugs.append([]); _cells.append([]); var ln := plan.lines[i]
		for k in SECS: by[i].append([]); bugs[i].append(0); _cells[i].append(_near(i, k))
		var spots := []                # guns first, then a man every 3 m or so between them
		for g in plan.guns.size(): if plan.guns[g].line == i: var q := Vector2(plan.guns[g].pos.x, plan.guns[g].pos.z); spots.append([q, g, nearest(i, q)])
		for h in range(2, ln.size() - 2, 3):
			var free := true
			for s in spots: free = free and (s[1] < 0 or ln[h].distance_to(s[0]) > 2.4)
			if free: spots.append([ln[h], -1, h])
		for s: Array in spots:
			var o := Post.new(); o.line = i; o.gun = s[1]; o.idx = s[2]; var q: Vector2 = ln[o.idx]; o.sec = sec_of(q.x); o.at = plan.at(q, 0.75 if plan._deep(q) else 0.0); posts.append(o); by[i][o.sec].append(posts.size() - 1)
	for n in plan.reserve.size(): var r := plan.reserve[n]; var o := Post.new(); o.line = plan.reserve_line[n]; o.rest = true; o.idx = nearest(o.line, Vector2(r.x, r.z)); o.sec = sec_of(r.x); o.at = r; posts.append(o); rests.append(o)
	for n in plan.links.size(): var i := plan.link_from[n]; _join.append([i, nearest(i, plan.links[n][0]), nearest(i + 1, plan.links[n][-1])])
	for i in LINES:                  # who stands where when it starts
		for k in SECS:
			var want: int = START[i]; var all: Array = by[i][k]; var step := maxf(float(all.size()) / want, 1.0); var j := 0.0
			while j < all.size(): _born(all[int(j)]); j += step
	for o in posts.size(): if posts[o].rest: _born(o)

func nearest(i: int, q: Vector2) -> int:
	var b := 0; var bd := 1e9; var ln := plan.lines[i]
	var c := int((q.x + Defence.HALF) / (Defence.HALF * 2.0) * ln.size())      # a line runs steadily from left to right: only look near where it should be
	for h in range(clampi(c - 90, 0, ln.size() - 1), clampi(c + 90, 1, ln.size())): var d := ln[h].distance_squared_to(q); if d < bd: bd = d; b = h
	return b

func _near(i: int, k: int) -> PackedInt32Array:
	var out := PackedInt32Array(); var w := Defence.HALF * 2.0 / SECS; var x := -Defence.HALF + k * w
	while x < -Defence.HALF + (k + 1) * w:
		var z := plan.z_at(i, x)
		for o: float in [-6.0, 2.0]: var c := int((z + o + 500.0) / 8.0) * Horde.CW + int((x + 450.0) / 8.0); if c not in out: out.append(c)
		x += 4.0
	return out

func _born(o: int) -> int:
	var i := state.find(NONE); if i < 0: return -1
	state[i] = POST; hp[i] = TOUGH * (2.0 if posts[o].gun >= 0 else 1.0); post[i] = o; posts[o].man = i; pos[i] = posts[o].at; owed[i] = 0.0; cool[i] = rng.randf() * RIFLE_EVERY; why[i] = HOLD; yaw[i] = 0.0
	var b := battle.horde.blows(); took[i] = b[i]; return i

func free_(i: int) -> void:
	if post[i] >= 0: posts[post[i]].man = -1
	post[i] = -1

# --- getting from one trench to another

func _part(l: PackedVector2Array, a: int, b: int) -> PackedVector2Array:
	if a <= b: return l.slice(a, b + 1)
	var r := l.slice(b, a + 1); r.reverse(); return r

func route(la: int, a: int, lb: int, b: int) -> PackedVector2Array:
	if la == lb: return _part(plan.lines[la], a, b)
	var fwd := lb > la; var from := la if fwd else la - 1; var best := 1e9; var bn := -1
	for n in _join.size():
		if _join[n][0] != from: continue
		var ja: int = _join[n][1 if fwd else 2]; var jb: int = _join[n][2 if fwd else 1]
		var c := absf(a - ja) + plan.links[n].size() + absf(b - jb) * (1.0 if absi(lb - la) == 1 else 0.5)
		var s := sec_of(plan.lines[la][ja].x)
		if held[s] > la and not fwd: c += 60.0
		if c < best: best = c; bn = n
	var ja: int = _join[bn][1 if fwd else 2]; var jb: int = _join[bn][2 if fwd else 1]
	var out := _part(plan.lines[la], a, ja); var k := plan.links[bn].duplicate(); if not fwd: k.reverse()
	out.append_array(k); out.append_array(route(la + 1 if fwd else la - 1, jb, lb, b)); return out

func send(i: int, o: int, reason: int, delay := 0.0) -> void:
	var here := Vector2(pos[i].x, pos[i].z); var la := LAST; var a := 0; var bd := 1e9
	for l in LINES: var h := nearest(l, here); var d := plan.lines[l][h].distance_to(here); if d < bd: bd = d; la = l; a = h
	free_(i); post[i] = o; posts[o].man = i; way[i] = route(la, a, posts[o].line, posts[o].idx); way[i].append(Vector2(posts[o].at.x, posts[o].at.z)); walked[i] = 0.0; state[i] = GO; why[i] = reason; wait[i] = delay

func open_post(l: int, k: int, x: float, guns_first := true) -> int:
	var best := -1; var bd := 1e9
	for o: int in by[l][k]:
		var p := posts[o]; if p.man >= 0: continue
		var d := absf(p.at.x - x) - (500.0 if p.gun >= 0 and guns_first else 0.0)
		if d < bd: bd = d; best = o
	return best

func men_of(l: int, k: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for o: int in by[l][k]: if posts[o].man >= 0: out.append(posts[o].man)
	return out

func resting(x: float, most: int) -> Array:
	var r := []
	for p in rests: if p.man >= 0 and state[p.man] == POST and absf(p.at.x - x) < 190.0: r.append(p.man)
	r.sort_custom(func(a, b): return absf(pos[a].x - x) < absf(pos[b].x - x)); return r.slice(0, most)

# --- the officers, twice a second

func command() -> void:
	var all := battle.horde.coarse; var n := Horde.CW * Horde.CH
	for l in LINES: for k in SECS:
		var t := 0
		for c in _cells[l][k]: t += all[n + c]
		bugs[l][k] = t
	for k in SECS:
		var h := held[k]
		if h < LINES and push[k] < 0.0:
			var men := men_of(h, k); var need: int = NEED[h]; swamped[k] = swamped[k] + 1 if bugs[h][k] > men.size() * SWAMP else 0
			var cut := k > 0 and k < SECS - 1 and held[k - 1] > h and held[k + 1] > h      # both neighbours gone
			if h < LAST and clock > 5.0 and (men.size() < need * BREAK or (cut and men.size() < need * 0.7) or swamped[k] >= 3): _fall_back(k, men)
			elif h == LAST and men.is_empty() and resting(mid(k), 1).is_empty(): held[k] = LINES; fell[k] = clock; _note("broken", k, LAST)
			elif men.size() < need * 0.8 and clock - asked[k] > 8.0: _help(k, h, need - men.size())
		if held[k] > 0: _forward(k)
		if held[k] < LINES: _recrew(k)
	fresh -= 0.5
	if fresh <= 0.0: fresh = FRESH; _squad()
	_blocks()

func _note(what: String, k: int, l: int) -> void: log.append([clock, what, k, l]); battle.tell(what, k, l)

func _fall_back(k: int, men: PackedInt32Array) -> void:
	var l := held[k] + 1; held[k] = l; fell[k] = clock; _note("back", k, l); var n := 0
	for i in men:
		var o := open_post(l, k, pos[i].x)
		if o < 0: for s: int in [k - 1, k + 1]: if o < 0 and s >= 0 and s < SECS: o = open_post(l, s, pos[i].x)
		if o >= 0: send(i, o, BACK, STAY if n % 4 == 3 else rng.randf() * 1.0)
		n += 1

func _help(k: int, l: int, want: int) -> void:
	var squad := resting(mid(k), clampi(want, 4, 10))
	if squad.size() < 4 and l < LAST:          # nobody resting: thin out the line behind
		for i in men_of(l + 1, k): if squad.size() < 6 and state[i] == POST and posts[post[i]].gun < 0 and men_of(l + 1, k).size() - squad.size() > 4: squad.append(i)
	if squad.size() < 2: return
	asked[k] = clock
	for i: int in squad: var o := open_post(l, k, pos[i].x); if o >= 0: send(i, o, HOLD, rng.randf() * 2.0)

func _forward(k: int) -> void:
	var l := held[k] - 1
	if push[k] < 0.0:
		if clock - fell[k] < REST or bugs[l][k] >= QUIET or (held[k] < LINES and bugs[held[k]][k] >= QUIET): return
		var squad := resting(mid(k), 16)
		if held[k] < LINES: for i in men_of(held[k], k): if squad.size() < 18 and state[i] == POST and posts[post[i]].gun < 0 and men_of(held[k], k).size() > 12: squad.append(i)
		if squad.size() < 12: return
		push[k] = clock; _note("forward", k, l)
		for i: int in squad: var o := open_post(l, k, mid(k) + rng.randf_range(-36, 36)); if o >= 0: send(i, o, FORWARD, rng.randf() * 1.5)
		return
	var men := men_of(l, k); var there := 0
	for i in men: there += int(state[i] == POST)
	if there >= 8 and bugs[l][k] < QUIET * 2: held[k] = l; push[k] = -1.0; asked[k] = clock; _note("taken", k, l)
	elif men.size() < 6 or clock - push[k] > 75.0:
		push[k] = -1.0; fell[k] = clock; _note("failed", k, l)
		if held[k] < LINES: for i in men: var o := open_post(held[k], k, pos[i].x); if o >= 0: send(i, o, BACK)

func _recrew(k: int) -> void:
	for l in range(held[k], LINES):
		for o: int in by[l][k]:
			if posts[o].gun < 0 or posts[o].man >= 0: continue
			var best := -1
			for i in men_of(l, k): if state[i] == POST and posts[post[i]].gun < 0 and (best < 0 or absf(pos[i].x - posts[o].at.x) < absf(pos[best].x - posts[o].at.x)): best = i
			if best >= 0: send(best, o, HOLD); hp[best] = maxf(hp[best], TOUGH)

## Ten new men walk in from the rear, to whichever resting place is emptiest.
func _squad() -> void:
	var here := 0
	for s in state: here += int(s != NONE)
	if here > FULL - 10: return
	var best := -1; var bn := 4
	for q in rests.size() / 10:
		var n := 0
		for a in 10: n += int(rests[q * 10 + a].man < 0)
		if n > bn: bn = n; best = q
	if best < 0: return
	for a in 10:
		var o := posts.find(rests[best * 10 + a]); if posts[o].man >= 0: continue
		var i := _born(o); if i < 0: return
		var z := 180.0 + a % 2 * 2.0; var x := posts[o].at.x; pos[i] = Vector3(x, land.ground(x, z), z); state[i] = GO; why[i] = HOLD; wait[i] = 0.0; walked[i] = 0.0; way[i] = PackedVector2Array([Vector2(x, z), Vector2(x, posts[o].at.z)])

## Where a held trench runs into a lost one, a barricade goes up. Only to be seen so far: bugs do not notice it.
func _blocks() -> void:
	blocks.clear()
	for k in SECS - 1:
		if held[k] == held[k + 1]: continue
		var l := mini(held[k], held[k + 1]); var x := -Defence.HALF + (k + 1) * Defence.HALF * 2.0 / SECS; blocks.append([l, x, 1.0 if held[k] < held[k + 1] else -1.0])

# --- every step

func step(dt: float) -> void:
	clock += dt; tick -= dt; var hz := battle.horde; var blow := hz.blows()
	if tick <= 0.0: tick = 0.5; command()
	hz.men.clear(); var crew := PackedByteArray(); crew.resize(crewed.size()); var seen := hz.targets
	for i in MAX:
		if state[i] == NONE: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var b := blow[i]
		if b > took[i]: owed[i] = minf(owed[i] + b - took[i], 4.0); took[i] = b
		if owed[i] > 0.0:
			var hit := minf(owed[i], 4.0 * dt); owed[i] -= hit; hp[i] -= hit
			if hp[i] <= 0.0: free_(i); state[i] = NONE; lost_men += 1; battle.corpse(pos[i]); hz.men.append(Vector4(0, -90, 0, 0)); continue
		var g := posts[post[i]].gun if state[i] == POST and post[i] >= 0 else -1
		if state[i] == GO: _go(i, dt)
		if g >= 0: crew[g] = 1; _gun(g, seen[i], dt)
		elif state[i] == POST or why[i] == FORWARD:
			cool[i] -= dt
			if cool[i] <= 0.0: _rifle(i, seen[i])
		hz.men.append(Vector4(pos[i].x, pos[i].y, pos[i].z, 2.0 + g if g >= 0 else (0.5 if state[i] == GO and why[i] != FORWARD else 1.0)))
	if crew != crewed: crewed = crew; hz.guns_changed = true
	hz.guns.clear()
	for g in crewed.size(): var e := plan.guns[g].pos; hz.guns.append(Vector4(e.x, e.y, e.z, crewed[g])); hz.guns.append(Vector4(sin(gun_yaw[g]), -cos(gun_yaw[g]), Defence.ARC, plan.guns[g].yaw))
	for c in 113:
		var x := c * 8.0 - 450.0; var h := held[sec_of(x)]; var z := []
		for l in LINES: z.append(plan.z_at(l, x))
		hz.cols[c * 2] = Vector4(z[0], z[1], z[2], z[3]); hz.cols[c * 2 + 1] = Vector4(z[4], z[h] if h < LINES else z[LAST] + 60.0, 0, 0)

func _go(i: int, dt: float) -> void:
	if wait[i] > 0.0: wait[i] -= dt; return
	var w := way[i]; var left := (WALK if why[i] == HOLD else RUN) * dt; var p := Vector2(pos[i].x, pos[i].z); var h := int(walked[i])
	while left > 0.0 and h < w.size():
		var d := p.distance_to(w[h])
		if d <= left: p = w[h]; left -= d; h += 1
		else: var to := (w[h] - p) / d; p += to * left; left = 0.0; yaw[i] = lerp_angle(yaw[i], atan2(-to.x, -to.y), minf(8.0 * dt, 1.0))
	walked[i] = h
	if h >= w.size(): state[i] = POST; why[i] = HOLD; pos[i] = posts[post[i]].at; yaw[i] = (fposmod(i * 0.618, 1.0) - 0.5) * 0.7; return
	pos[i] = Vector3(p.x, land.ground(p.x, p.y), p.y)

## How far a shot travels before the ground stops it.
func reach(o: Vector3, d: Vector3, far: float) -> float:
	var t := 5.0; var leaf := 0.0
	while t < far:
		var p := o + d * t
		if land.ground(p.x, p.z) > p.y: return t
		if land.in_wood(p.x, p.z): leaf += 1.5; if leaf > 15.0: return t
		t += 1.5
	return far

func _gun(g: int, t: Vector4, dt: float) -> void:
	var on := t.w > 0.5; gun_cool[g] -= dt; var e := plan.guns[g].pos
	if on: gun_want[g] = clampf(atan2(t.x - e.x, e.z - t.z), plan.guns[g].yaw - Defence.ARC, plan.guns[g].yaw + Defence.ARC)
	gun_yaw[g] = move_toward(gun_yaw[g], gun_want[g], GUN_TURN * dt)
	if not on or absf(gun_yaw[g] - gun_want[g]) > 0.06: gun_cool[g] = maxf(gun_cool[g], 0.0); return
	while gun_cool[g] <= 0.0:
		gun_cool[g] += 1.0 / GUN_RATE; var far := Vector2(t.x - e.x, t.z - e.z).length(); var a := gun_yaw[g] + rng.randfn(0, GUN_SPREAD)
		var d := Vector3(sin(a) * far, t.y + rng.randf_range(0.5, 1.1) - e.y, -cos(a) * far).normalized(); battle.fire(e, d, reach(e, d, Defence.REACH + 15.0), PUNCH)

func _rifle(i: int, a: Vector4) -> void:
	if a.w < 0.5: cool[i] = 0.2; return
	cool[i] = RIFLE_EVERY * rng.randf_range(0.8, 1.2) * (1.6 if state[i] == GO else 1.0)
	var o := pos[i] + Vector3(0, 1.35, -0.6); var t := Vector3(a.x + rng.randfn(0, 0.25), a.y + 0.85, a.z + 0.3 + rng.randfn(0, 0.25))
	var d := (t - o).normalized(); yaw[i] = atan2(-d.x, -d.z); battle.fire(o, d, reach(o, d, RIFLE_RANGE + 15.0), 0.0)

func count() -> int:
	var t := 0
	for s in state: t += int(s != NONE)
	return t
