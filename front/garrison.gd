class_name Garrison extends RefCounted
## The men on the new ground, and the officers who move them. The front is cut into 12 sectors; each decides for itself:
## hold, fall back through the link trenches, call reserves, go forward again.
## Officers only know what men can see: bugs in or beside a trench. All numbers are ours: first guesses.

const MAX := Horde.MEN
const LINES := Defence.LINES
const PARTS := 16              # what the officers do, spread over the steps of half a second
const LAST := LINES - 1
const FULL := 1000              # men the front is kept up to
const START := [20, 20, 10, 2, 20]   # men a sector has on each line at the start: in squads of ten; the fourth line is kept nearly empty, to fall back into. The last number is for a strongpoint
var SECS := 12
const TOUGH := 10.0             # blows a man takes; 4 a second at most
const WALK := 3.2               # m/s through a trench
const RUN := 5.0                # falling back or going forward. A bug does 6-8
const RIFLE_EVERY := 0.7
const RIFLE_RANGE := 110.0
const GUN_RATE := 30.0
const GUN_TURN := 0.8
const GUN_SPREAD := 0.008
const PUNCH := 1.5
const NEED := [22, 20, 18, 16, 28]      # men a sector wants on each line while that line is the one that holds; the last: a strongpoint, for the two sectors it stands between
const PACK := 2.0               # s to take a gun off its mount, and the same to set it up again elsewhere
const LUG := 2.0                # m/s with it
const STAYS := 12.0             # s a gun stands before it is moved again
var share := 0.75               # what each gun on a direction leaves for the next: low spreads them out, high bunches them
var gain := 0.04                # it must get this much better to be worth it
const BREAK := 0.35             # share of them left when it falls back
const SWAMP := 3                # bugs per man in and beside the trench: more than that for 1.5 s and they leave while they can
const STAY := 6.0               # s the rear guard, one man in four, holds on after the order
const QUIET := 16               # a trench with fewer bugs than this can be taken back
const REST := 18.0              # s after losing a trench before anyone tries
const FRESH := 9.0             # s between new squads of ten setting out from the far rear
const WORN := 1.0               # a squad this tired wants to be relieved
const TIRES := 260.0            # s on the front line until then when nothing happens; half of that while there are bugs at the trench
const RESTS := 45.0             # s behind the lines until it is fresh again
const LEAN := 5                 # a squad this small goes back whatever happens
const DART := 3.5                # blows a termagant's shot is worth: three hits and he is down. Ours
const DARTED := 0.7               # chance that one going close past makes him duck, for DART_LOW s. Ours
const DART_LOW := 1.1
# Fire builds up on a stretch of trench: every shot that comes close heats 8 m of it, and half as much the 8 m to either side. All ours.
const FADES := 5.0               # s in which it falls to a third
const FEW := 1.0                 # a few stray shots: no more than a man ducking
const HEAVY := 4.5               # steady fire: pinned down altogether
const HELD_LOW := 2.2            # s longer he stays down there
const BURSTS := 1.5              # what a shot of a Warrior's counts, a termagant's 1
const GO_DOWN := 1.0             # chance a second that a man on a stretch under steady fire goes down before one comes close to him
const EASED := 0.15              # once down under steady fire he stays there until it has eased to this (0..1), and up to LINGERS s more, each man his own time
const LINGERS := 2.5
const FIGHTS := 3.0              # s he stays up after the last one was that near, so that he does not bob up and down
const UP_AT := 12.0              # m: with one this near he gets up and fights, whatever is flying
const PINNED := 0.015            # nerve a second it costs a squad to lie under steady fire
const LIMP := 3.0               # blows left (of 10) at which a man goes back to have it seen to
const HEAL := 30.0
const LIES := 110.0              # s a man lives who cannot walk, unless he is fetched
var belt := 3000.0              # ours: rounds a machine gun can have beside it: 100 s of firing without a pause
const CRATE := 1500.0           # ours: rounds a carrier brings
const CELLAR := 10.0            # ours: crates a strongpoint keeps under its mound. All it has once it is cut off
const LOW := 750.0              # ours: with less than this beside it a gun only fires at what is close
const CLOSE := 80.0             # ours: m
const CARRIERS := 4             # per forward dump, for the 110 m before it
const RUNNERS := 2              # ours: riflemen per dump, from the lines behind the fight, who run up a crate when a gun is nearly out
const HAULERS := 3              # bring crates from the rear dump to the forward one
const STOCK := 24.0             # ours: crates at a forward dump at the start, and the most it holds
const JOG := 4.2                # m/s with empty hands
const BEARERS := 2              # pairs per aid post
enum {NONE, POST, GO, DOWN, CARRIED}
# Nerve: 1 steady, 0 they run. All ours, first guesses.
const SHAKEN := 0.5             # below this a squad shoots badly and is not sent anywhere
const HEARTENED := 0.6          # a squad that ran goes back to work with this much
const PER_MAN := 0.10           # what losing one man of the squad costs
const PER_BUG := 0.012          # a second, for each bug per man in and beside their trench, four at most
const ALONE := 0.012            # a second, with both neighbours gone or shut in; and as much again beside a gun without rounds
const SIGHT_OF := 0.15          # what it costs to see others run, within 45 m
const CLAWED := 0.02            # a second, for each Warrior within 28 m, three at most
const SHOT_AT := 0.006          # each time a shot of the hive's bursts beside one of them
const CALMS := 0.02             # a second when it is quiet; twice that resting or at the rallying place
enum {HOLD, BACK, FORWARD, HURT, RELIEF, MARCH, JOB, FEAR}

class Post:
	var at: Vector3; var line: int; var sec: int; var idx: int; var gun := -1; var man := -1; var rest := false; var fort := -1; var out := 0.0      # out: which way he looks

class Team:                      # a squad: ten men who go up and come back together
	var men: Array[int] = []; var tired := 0.0; var line := 0; var sec := 0; var resting := false; var home := -1; var relief := -1; var relieves := -1; var stays := false; var nerve := 1.0; var grit := 1.0; var ran := false; var rally := Vector2.ZERO; var since := 0.0      # grit: some are harder to frighten | ran: they broke, and are running or getting their breath back | stays: holds a strongpoint on the third line, nobody else may send for it
class Hand:                      # a carrier, or two bearers with a stretcher
	var man: int; var bearer: bool; var hauler: bool; var dump: int; var stage := 0; var target := -1; var full := false; var runner := false

class Crew:                      # the men of a mortar pit or a field gun
	var spots: Array[Vector3] = []; var men: Array[int] = []; var field: bool; var line: int; var sec: int; var away := false; var fight := false; var dead := false

var crews: Array[Crew] = []      # first the mortars, then the field guns, in the order of the plan
var crew_of := PackedInt32Array()    # which each man belongs to, -1 = none
var fear := true                 # for tests: false = nobody loses his nerve
var nervy := 1.0                 # for tests: how much everything that frightens them counts
var fled := []                   # [time, squad, sector, line, men, x, z] of each squad that broke
var teams: Array[Team] = []
var team := PackedInt32Array()   # squad of each man, -1 = none
var homes := PackedInt32Array()  # which squad each resting place belongs to
var takes := PackedInt32Array()  # the post a man on his way up will take over from somebody
var bitten := PackedFloat32Array()   # when he was last hurt
var heat := PackedFloat32Array()     # fire coming in, per line and 8 m
var lay := [0.0, 0.0]                # seconds men have kept their heads down; of those, on a stretch under steady fire
var stuck := PackedByteArray()       # 1: down under steady fire, until it eases
var brave := PackedFloat32Array()    # until when he is up because they are on him
var ducks := PackedFloat32Array()    # until when he keeps his head down: he does not shoot, or badly
var hands: Array[Hand] = []
var laden := PackedByteArray()
var stock := PackedFloat32Array()    # crates at each forward dump
var tents := PackedInt32Array()  # man on each place in the camp
var ammo := PackedFloat32Array()
var cellar := PackedFloat32Array()   # crates in each strongpoint
var empty := PackedByteArray()   # guns with nothing left: 1 until somebody brings some
var thrift := 0.0                # s guns held their fire to save rounds
var idle := false                # for tests: no carrier moves
var told := {}                   # when a shortage was last reported, per sector or strongpoint
var fposts: Array = []           # posts in each strongpoint
var gone := PackedByteArray()    # strongpoints lost, those on the third line only: the others go with their sectors
var cut := PackedByteArray()     # strongpoints with the line lost on both sides
var called := PackedFloat32Array()
var carry := PackedFloat32Array()    # per gun: s until it stands again
var carry_all := PackedFloat32Array()
var carry_to := PackedInt32Array()
var stood := PackedFloat32Array()    # since when it stands where it is
var threat: Array[PackedFloat32Array] = []   # per strongpoint: what comes from each of 20 directions
var _round: Array = []
var _prior := PackedFloat32Array()
var moves: Array = []            # [time, strongpoint, from, to]
var dry := PackedFloat32Array()  # s each gun has stood silent for want of rounds, with a man behind it
var spent := PackedFloat32Array()    # rounds each has fired
var _pelt := PackedInt32Array()
var _whizz := PackedInt32Array()
var did := {"shot by termagants": 0, "ducked": 0, "relieved": 0, "crates": 0, "hauled": 0, "walked back": 0, "carried back": 0, "died waiting": 0, "overrun": 0, "back in the fight": 0, "guns moved": 0, "ran dry": 0, "run up by squads": 0, "dumps lost": 0, "crewmen lost": 0, "crews wiped out": 0, "crews pulled back": 0, "squads ran": 0, "rallied": 0, "ran again": 0}
var _turn := 0
var _next := PARTS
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

func sec_of(x: float) -> int: return clampi(int((x + plan.HALF) / (plan.HALF * 2.0) * SECS), 0, SECS - 1)
func fort_of(k: int) -> int: return k * plan.FORTS[-1][1] / SECS * 2      # numbered from left to right, the first and every other one stand on the last line
func mid(k: int) -> float: return -plan.HALF + (k + 0.5) * plan.HALF * 2.0 / SECS

func setup(b: Battle, l: Land, p: Defence) -> void:
	battle = b; land = l; plan = p; rng.seed = 99; SECS = plan.SECS
	held.resize(SECS); fell.resize(SECS); push.resize(SECS); asked.resize(SECS); swamped.resize(SECS); fell.fill(-99.0); push.fill(-1.0); asked.fill(-99.0)
	heat.resize(LINES * 113)
	for a: Variant in [pos, hp, state, why, post, took, owed, cool, wait, walked, yaw, team, takes, bitten, ducks, stuck, brave, crew_of, _pelt, _whizz]: a.resize(MAX)
	laden.resize(MAX); post.fill(-1); team.fill(-1); crew_of.fill(-1); takes.fill(-1); homes.resize(plan.reserve.size() / 10); homes.fill(-1); tents.resize(plan.camp.size()); tents.fill(-1); ammo.resize(plan.guns.size()); ammo.fill(belt); empty.resize(plan.guns.size()); dry.resize(plan.guns.size()); spent.resize(plan.guns.size()); way.resize(MAX)
	for g in plan.guns: gun_yaw.append(g.yaw); gun_want.append(g.yaw); gun_cool.append(0.0); crewed.append(0)
	for i in LINES:
		by.append([]); bugs.append([]); _cells.append([]); var ln := plan.lines[i]
		for k in SECS: by[i].append([]); bugs[i].append(0); _cells[i].append(_near(i, k))
		if i == LAST: _man_forts(); continue
		var spots := []                # guns first, then a man every 3 m or so between them
		for g in plan.guns.size(): if plan.guns[g].line == i and plan.guns[g].fort < 0: var q := Vector2(plan.guns[g].pos.x, plan.guns[g].pos.z); spots.append([q, g, nearest(i, q)])
		for h in range(2, ln.size() - 2, 3):
			var free := plan.fort_at(ln[h]) == null
			for s in spots: free = free and (s[1] < 0 or ln[h].distance_to(s[0]) > 2.4)
			if free: spots.append([ln[h], -1, h])
		for s: Array in spots:
			var o := Post.new(); o.line = i; o.gun = s[1]; o.idx = s[2]; var q: Vector2 = ln[o.idx]; o.sec = sec_of(q.x); o.at = plan.at(q, 0.75 if plan._deep(q) else 0.0); posts.append(o); by[i][o.sec].append(posts.size() - 1)
	for n in plan.reserve.size(): var r := plan.reserve[n]; var o := Post.new(); o.line = plan.reserve_line[n]; o.rest = true; o.idx = nearest(o.line, Vector2(r.x, r.z)); o.sec = sec_of(r.x); o.at = r; posts.append(o); rests.append(o)
	for n in plan.links.size(): var i := plan.link_from[n]; _join.append([i, nearest(i, plan.links[n][0]), nearest(i + 1, plan.links[n][-1]), plan.wide[n]])
	var groups := []                 # who stands where when it starts
	for i in LAST: for k in SECS: groups.append([by[i][k], START[i]])
	for n in fposts.size(): groups.append([fposts[n], START[LAST]])
	for gr: Array in groups:
		if true:
			var want: int = gr[1]; var all: Array = gr[0].filter(func(o: int) -> bool: return posts[o].gun >= 0); all.append_array(gr[0].filter(func(o: int) -> bool: return posts[o].gun < 0))
			var some := all.filter(func(o: int) -> bool: return posts[o].gun >= 0); var rest_ := all.slice(some.size()); var left := maxi(want - some.size(), 0); var step := maxf(float(rest_.size()) / maxf(left, 1), 1.0); var j := 0.0
			while j < rest_.size() and left > 0: some.append(rest_[int(j)]); j += step; left -= 1
			some.sort_custom(func(a: int, b: int) -> bool: return posts[a].at.x < posts[b].at.x); var t: Team
			for n in some.size():
				if n % 10 == 0: t = _new_team(); t.tired = rng.randf() * 0.7
				_join_team(_born(some[n]), teams.size() - 1)
	for q in homes.size():
		var t := _new_team(); t.home = q; homes[q] = teams.size() - 1; t.tired = rng.randf() * 0.5
		for a in 10: _join_team(_born(posts.find(rests[q * 10 + a])), teams.size() - 1)
	for n in tents.size():                 # half the camp is there, some of the rest are on the road
		if n / 10 % 2 == 0: tents[n] = _man(plan.camp[n])
		elif n < 120: var z := 330.0 + n / 20 * 95.0; tents[n] = _man(plan.at(Vector2(plan.camp[n].x + n % 2 * 1.4, z + n % 10 / 2 * 2.0))); _march(tents[n], n)
	stock.resize(plan.WARD); stock.fill(STOCK)
	for d in plan.WARD:
		for n in CARRIERS + HAULERS + BEARERS: var h := Hand.new(); h.bearer = n >= CARRIERS + HAULERS; h.hauler = not h.bearer and n >= CARRIERS; h.dump = d; h.man = _man(_yard(h)); hands.append(h)
		for n in RUNNERS: var h := Hand.new(); h.runner = true; h.dump = d; h.man = -1; hands.append(h)
	for n in plan.mortars.size() + plan.artillery.size():
		var c := Crew.new(); c.field = n >= plan.mortars.size(); var m := plan.artillery[n - plan.mortars.size()] if c.field else plan.mortars[n]; c.sec = sec_of(m.x); c.line = -1
		while c.line < LAST and plan.z_at(c.line + 1, clampf(m.x, 1.0 - plan.HALF, plan.HALF - 1.0)) < m.z: c.line += 1
		for a: Array in ([[-1.7, 1.2], [1.6, 0.8], [0.7, 3.2]] if c.field else [[-1.3, 1.2], [1.3, 1.2]]): c.spots.append(plan.at(Vector2(m.x + a[0], m.z + a[1])))
		crews.append(c)
		for a in c.spots.size(): var i := _man(c.spots[a]); c.men.append(i); if i >= 0: crew_of[i] = n

## Posts in the strongpoints: the guns on top, riflemen in the trench all round. Three sectors share one on the last line, so all have the same list.
func _man_forts() -> void:
	for n in plan.forts.size():
		var f := plan.forts[n]; var all := []; var spots := []; var ln := plan.lines[f.line]
		for g in f.guns: spots.append([plan.pit_at(n, plan.guns[g].pit, STAND), g])
		for h in range(1, f.ring.size() - 1, 2): spots.append([f.ring[h], -1])
		for h in range(f.west + 1, f.east, 2): spots.append([ln[h], -1])
		for s: Array in spots:
			var q: Vector2 = s[0]; var o := Post.new(); o.line = f.line; o.fort = n; o.gun = s[1]; var w := plan.fort_way(q); o.idx = w[0] if w.size() else nearest(f.line, q); o.sec = sec_of(q.x)
			o.at = plan.at(q, 0.0 if o.gun >= 0 else 0.75); o.out = atan2(f.c.x - q.x, f.c.y - q.y); posts.append(o); all.append(posts.size() - 1)
		fposts.append(all); if f.line == LAST: for k in SECS: if fort_of(k) == n: by[LAST][k] = all
		var cells := []                  # ground within 130 m: which cell, which direction, how much a bug there matters, and whether it is near enough to be noticed even if nobody has a clear view
		for b in range(-17, 18): for a in range(-17, 18):
			var p := f.c + Vector2(a, b) * 8.0; var d := p.distance_to(f.c); var c := Vector2i(int((p.x + 450.0) / 8.0), int((p.y + 500.0) / 8.0))
			if d < 10.0 or d > 130.0 or c.x < 0 or c.x >= Horde.CW or absf(p.x) > plan.HALF: continue
			cells.append([c.y * Horde.CW + c.x, int(fposmod(atan2(p.x - f.c.x, f.c.y - p.y), TAU) / TAU * DIRS) % DIRS, 40.0 / maxf(d, 20.0), d < 45.0])
		_round.append(cells); var t := PackedFloat32Array(); t.resize(DIRS); threat.append(t)
	cellar.resize(fposts.size()); cellar.fill(CELLAR); gone.resize(fposts.size()); cut.resize(fposts.size()); called.resize(fposts.size()); called.fill(-99.0); carry.resize(plan.guns.size()); carry_all.resize(plan.guns.size()); carry_to.resize(plan.guns.size()); stood.resize(plan.guns.size()); stood.fill(-99.0)
	for b in DIRS: var y := absf(wrapf((b + 0.5) * TAU / DIRS, -PI, PI)); _prior.append(4.0 if y < 0.9 else 2.8 if y < 2.0 else 0.8)

const DIRS := 20
const STAND := 4.4               # m from the middle: the man behind his gun
func inside(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for o: int in fposts[n]: if posts[o].man >= 0: out.append(posts[o].man)
	return out
## In a strongpoint that has the enemy on every side: no way out.
func _shut_in(i: int) -> bool: return state[i] == POST and post[i] >= 0 and posts[post[i]].fort >= 0 and cut[posts[post[i]].fort] == 1

# --- the officer of a strongpoint

func _fort(n: int) -> void:
	var f := plan.forts[n]
	if f.line != LAST: _island(n, f)
	for g in f.guns: while cellar[n] >= 1.0 and ammo[g] <= belt - CRATE: cellar[n] -= 1.0; ammo[g] += CRATE
	if _turn % 2 == n % 2: _watch(n); _move_guns(n, f)

## One on the third line belongs to nobody's sector: its men stay when the line goes, and it is manned from the rear as long as there is a way in.
func _island(n: int, f: Defence.Fort) -> void:
	var a := held[sec_of(f.c.x - 12.0)]; var b := held[sec_of(f.c.x + 12.0)]; var shut := int(a > f.line and b > f.line)
	var men := inside(n); var there := 0; var idle := []
	for i in men: if state[i] == POST: there += 1; if posts[post[i]].gun < 0: idle.append(i)
	if gone[n]:
		if there >= 8: gone[n] = 0; _note("manned", n, -1)
	elif men.is_empty(): gone[n] = 1; _note("lost", n, -1)
	if shut != cut[n]: cut[n] = shut; if not gone[n]: _note("cut off" if shut else "reached", n, -1)
	for o: int in fposts[n]:
		if posts[o].gun < 0 or posts[o].man >= 0 or idle.is_empty(): continue
		var i: int = idle.pop_back(); send(i, o, HOLD); hp[i] = maxf(hp[i], TOUGH)
	if shut or men.size() >= 16 or clock - called[n] < 8.0 or (gone[n] and bugs[f.line][sec_of(f.c.x)] > 5): return
	var from := rested(f.c.x); if from.is_empty(): return
	called[n] = clock; var e := teams[from[0]]; var c := 0
	for i: int in e.men.duplicate():
		var o := -1; for q: int in fposts[n]: if posts[q].man < 0 and (o < 0 or posts[q].gun > posts[o].gun): o = q
		if o >= 0 and state[i] != DOWN: send(i, o, HOLD, c * 0.45); c += 1
	if c > 0 and e.home >= 0: homes[e.home] = -1; e.home = -1

func _watch(n: int) -> void:
	var all := battle.horde.coarse; var t := PackedFloat32Array(); t.resize(DIRS); var m := Horde.CW * Horde.CH
	for c: Array in _round[n]: var v := all[m + c[0]] if c[3] else all[c[0]]; if v > 0: t[c[1]] += v * c[2]
	for b in DIRS: threat[n][b] = lerpf(threat[n][b], t[b], 0.5)

## What a set of places for the guns is worth: every direction counts by what comes from there, each further gun on it for less than the one before.
func worth(n: int, pits: Array) -> float:
	var s := 0.0
	for b in DIRS:
		var y := (b + 0.5) * TAU / DIRS; var left := 1.0
		for p: int in pits: if absf(wrapf(y - p * TAU / Defence.PITS, -PI, PI)) <= Defence.ARC: left *= share
		s += (threat[n][b] + _prior[b]) * (1.0 - left)
	return s

## Picks the one gun and the one place that help most. Two at most are on the move, one always watches the rear.
func _move_guns(n: int, f: Defence.Fort) -> void:
	var pits := []; var busy := 0
	for g in f.guns: pits.append(carry_to[g] if carry[g] > 0.0 else plan.guns[g].pit); busy += int(carry[g] > 0.0)
	if busy >= 2: return
	var now := worth(n, pits); var best := now * (1.0 + gain); var bg := -1; var bp := 0
	for a in f.guns.size():
		var g := f.guns[a]; var was: int = pits[a]; if carry[g] > 0.0 or crewed[g] == 0 or clock - stood[g] < STAYS: continue
		for p in Defence.PITS:
			if p in pits: continue
			pits[a] = p; if not pits.any(func(q: int) -> bool: return q >= 4 and q <= 6): continue
			var v := worth(n, pits); if v > best: best = v; bg = g; bp = p
		pits[a] = was
	if bg < 0: return
	var from := plan.pit_at(n, plan.guns[bg].pit, STAND); carry_to[bg] = bp; carry_all[bg] = PACK * 2.0 + from.distance_to(plan.pit_at(n, bp, STAND)) / LUG; carry[bg] = carry_all[bg]; did["guns moved"] += 1; moves.append([clock, n, plan.guns[bg].pit, bp])

## A gun on its way across: it cannot fire. If its man falls it stays where he was bound for, as good as set up.
func _carry(dt: float) -> void:
	for g in carry.size():
		if carry[g] <= 0.0: continue
		carry[g] -= dt; var u := plan.guns[g]; var o: Post = null; for q: int in fposts[u.fort]: if posts[q].gun == g: o = posts[q]; break
		var a := plan.pit_at(u.fort, u.pit, STAND); var b := plan.pit_at(u.fort, carry_to[g], STAND); var k := clampf((carry_all[g] - carry[g] - PACK) / maxf(carry_all[g] - 2.0 * PACK, 0.1), 0.0, 1.0); var p := a.lerp(b, k); o.at = plan.at(p)
		if o.man >= 0 and state[o.man] == POST and post[o.man] >= 0 and posts[post[o.man]] == o: pos[o.man] = o.at; if k > 0.0 and k < 1.0: yaw[o.man] = atan2(a.x - b.x, a.y - b.y)
		if carry[g] > 0.0: continue
		carry[g] = 0.0; plan.set_up(u, carry_to[g]); gun_yaw[g] = u.yaw; gun_want[g] = u.yaw; stood[g] = clock; o.at = plan.at(b); o.out = -u.yaw; if o.man >= 0 and state[o.man] == POST: yaw[o.man] = o.out

func nearest(i: int, q: Vector2) -> int:
	var b := 0; var bd := 1e9; var ln := plan.ways[i]
	var c := int((q.x + plan.HALF) / (plan.HALF * 2.0) * ln.size())      # a line runs steadily from left to right: only look near where it should be
	for h in range(clampi(c - 90, 0, ln.size() - 1), clampi(c + 90, 1, ln.size())): var d := ln[h].distance_squared_to(q); if d < bd: bd = d; b = h
	return b

func _near(i: int, k: int) -> PackedInt32Array:
	if i == LAST:                    # at a strongpoint: all round it, wire and all
		var got := PackedInt32Array(); var f := plan.forts[fort_of(k)]
		for b in range(-3, 4): for a in range(-3, 4): var p := f.c + Vector2(a, b) * 8.0; if p.distance_to(f.c) < 23.0: got.append(int((p.y + 500.0) / 8.0) * Horde.CW + int((p.x + 450.0) / 8.0))
		return got
	var out := PackedInt32Array(); var w := plan.HALF * 2.0 / SECS; var x := -plan.HALF + k * w
	while x < -plan.HALF + (k + 1) * w:
		var z := plan.z_at(i, x)
		for o: float in [-6.0, 2.0]: var c := int((z + o + 500.0) / 8.0) * Horde.CW + int((x + 450.0) / 8.0); if c not in out: out.append(c)
		x += 4.0
	return out

func _born(o: int) -> int:
	var i := _man(posts[o].at); if i < 0: return -1
	hp[i] = TOUGH * (2.0 if posts[o].gun >= 0 else 1.0); post[i] = o; posts[o].man = i; yaw[i] = posts[o].out; return i

## A man standing somewhere, with no post yet.
func _man(at: Vector3) -> int:
	var i := state.find(NONE); if i < 0: return -1
	state[i] = POST; hp[i] = TOUGH; pos[i] = at; owed[i] = 0.0; cool[i] = rng.randf() * RIFLE_EVERY; why[i] = HOLD; yaw[i] = 0.0; post[i] = -1; team[i] = -1; crew_of[i] = -1; takes[i] = -1; bitten[i] = -99.0
	var b := battle.horde.blows(); took[i] = b[i]; _pelt[i] = battle.horde.pelt()[i]; _whizz[i] = battle.horde.whizz()[i]; return i

func _new_team() -> Team: var t := Team.new(); t.grit = rng.randf_range(0.75, 1.3); teams.append(t); return t
func _join_team(i: int, t: int) -> void:
	if i >= 0: team[i] = t; teams[t].men.append(i)
func _leave_team(i: int) -> void:
	if team[i] >= 0: teams[team[i]].men.erase(i)
	team[i] = -1; takes[i] = -1
## Do the forward dump and aid post still have a held trench in front of them?
func _forward_ok(d: int) -> bool: return maxi(held[sec_of(d * 110.0 + 5.0 - plan.HALF)], held[sec_of(d * 110.0 + 105.0 - plan.HALF)]) <= 2
func _yard(h: Hand) -> Vector3: var q := h.dump + plan.BATTERIES if not h.hauler and _forward_ok(h.dump) else _behind(h.dump); var p := plan.aid[q] if h.bearer else plan.dumps[q]; return _spot(p, 3.0, 7.0)
## Somewhere at a dump or an aid post: in its side trench, or on the ground by the road.
func _spot(p: Vector3, near: float, far: float) -> Vector3:
	var y := plan.bay_at(Vector2(p.x, p.z)); if y: return plan.at(y.a.lerp(y.b, rng.randf_range(0.1, 0.9)) + y.out * rng.randf_range(-0.9, 0.5))
	return plan.at(Vector2(p.x + rng.randf_range(-6, 6), p.z + rng.randf_range(near, far)))
func _march(i: int, n: int) -> void:
	way[i] = PackedVector2Array([Vector2(pos[i].x, plan.camp[n].z + 40.0), Vector2(plan.camp[n].x, plan.camp[n].z)]); walked[i] = 0.0; state[i] = GO; why[i] = MARCH; wait[i] = 0.0

func free_(i: int) -> void:
	if post[i] >= 0: posts[post[i]].man = -1
	post[i] = -1

# --- getting from one trench to another

func _part(l: PackedVector2Array, a: int, b: int) -> PackedVector2Array:
	if a <= b: return l.slice(a, b + 1)
	var r := l.slice(b, a + 1); r.reverse(); return r

func route(la: int, a: int, lb: int, b: int) -> PackedVector2Array:
	if la == lb: return _part(plan.ways[la], a, b)
	var fwd := lb > la; var from := la if fwd else la - 1; var best := 1e9; var bn := -1
	for n in _join.size():
		if _join[n][0] != from: continue
		var ja: int = _join[n][1 if fwd else 2]; var jb: int = _join[n][2 if fwd else 1]
		var c := absf(a - ja) + plan.links[n].size() + absf(b - jb) * (1.0 if absi(lb - la) == 1 else 0.5)
		if not _join[n][3]: c += 20.0      # the wide ones are easier going
		var s := sec_of(plan.ways[la][ja].x)
		if held[s] > la and not fwd: c += 60.0
		if c < best: best = c; bn = n
	var ja: int = _join[bn][1 if fwd else 2]; var jb: int = _join[bn][2 if fwd else 1]
	var out := _part(plan.ways[la], a, ja); var k := plan.links[bn].duplicate(); if not fwd: k.reverse()
	out.append_array(k); out.append_array(route(la + 1 if fwd else la - 1, jb, lb, b)); return out

func send(i: int, o: int, reason: int, delay := 0.0) -> void:
	free_(i); post[i] = o; posts[o].man = i; takes[i] = -1; _walk_to(i, posts[o].line, posts[o].idx, Vector2(posts[o].at.x, posts[o].at.z), reason, delay)

## Through the trenches to a point on a line, then to the spot itself.
func _walk_to(i: int, line: int, idx: int, end: Vector2, reason: int, delay := 0.0) -> void:
	var here := Vector2(pos[i].x, pos[i].z); var la := LAST; var a := 0; var bd := 1e9
	for l in plan.ways.size(): var h := nearest(l, here); var d := plan.ways[l][h].distance_to(here); if d < bd: bd = d; la = l; a = h
	var out := plan.bay_at(here); var into := plan.bay_at(end); way[i] = PackedVector2Array()
	if out and out == into: way[i].append(end); walked[i] = 0.0; state[i] = GO; why[i] = reason; wait[i] = delay; return
	if out: way[i] = out.path.duplicate(); way[i].reverse(); la = out.line; a = out.idx      # out through the passage
	var up := plan.fort_way(here) if out == null else []; var in_ := plan.fort_way(end) if into == null else []      # the same for a strongpoint
	if up.size(): way[i] = up[1].duplicate(); way[i].reverse(); la = up[2]; a = up[0]
	if in_.size(): line = in_[2]; idx = in_[0]
	if into: line = into.line; idx = into.idx
	way[i].append_array(route(la, a, line, idx)); if into: way[i].append_array(into.path)
	if in_.size(): way[i].append_array(in_[1])
	way[i].append(end); walked[i] = 0.0; state[i] = GO; why[i] = reason; wait[i] = delay

## To somewhere behind the lines: through the trench just in front of it.
func _walk_back(i: int, end: Vector3, reason: int, delay := 0.0) -> void:
	var e := Vector2(end.x, end.z); var l := LINES
	while l > 0 and plan.z_at(l, clampf(e.x, 1.0 - plan.HALF, plan.HALF - 1.0)) > e.y: l -= 1
	_walk_to(i, l, nearest(l, e), e, reason, delay)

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

## Squads fit to go up, nearest and freshest first.
func rested(x: float, fresh_ := 0.7, least := 6) -> Array:
	var r := []
	for t in teams.size(): var e := teams[t]; if e.resting and e.relieves < 0 and e.nerve > SHAKEN and e.tired < fresh_ and e.men.size() >= least and absf(pos[e.men[0]].x - x) < 190.0: r.append(t)
	r.sort_custom(func(a: int, b: int) -> bool: return absf(pos[teams[a].men[0]].x - x) + 60.0 * teams[a].tired < absf(pos[teams[b].men[0]].x - x) + 60.0 * teams[b].tired); return r

## Somewhere to stand on this line, or next door, or on the line behind.
func _place(l: int, k: int, x: float) -> int:
	for e: Array in [[l, k], [l, k - 1], [l, k + 1], [l + 1, k]]:
		if e[0] < LINES and e[1] >= 0 and e[1] < SECS and (e[1] == k or held[e[1]] <= e[0]): var o := open_post(e[0], e[1], x); if o >= 0: return o
	return -1

func _up(t: int, l: int, k: int, reason: int) -> int:
	var e := teams[t]; var n := 0
	for i: int in e.men.duplicate():
		if state[i] == DOWN: continue
		var o := _place(l, k, clampf(pos[i].x, mid(k) - 36.0, mid(k) + 36.0)); if o < 0: break
		send(i, o, reason, n * 0.45); n += 1
	if n > 0 and e.home >= 0: homes[e.home] = -1; e.home = -1
	return n

# --- nerve

## What frightens a squad, and what calms it. In a strongpoint they shoot worse, but nobody runs: there is a wall all round, and nowhere to go.
func _nerves() -> void:
	if not fear: return
	for t in teams.size():
		var e := teams[t]; if e.men.is_empty(): continue
		if e.ran: _breath(t, e); continue
		var h: int = held[e.sec]; var on := 0; for i in e.men: on += int(state[i] == POST and post[i] >= 0)
		var near: int = bugs[e.line][e.sec] if not e.resting and on * 2 >= e.men.size() else 0      # on the way there they see nothing yet
		var clawed: int = battle.hive.near(pos[e.men[0]], 28.0) if near > 0 else 0
		var under := pinned(e.men[0]); if under > 0.7 and e.men.size() >= 3: battle.tell_nerve("pinned", e.sec)
		if near <= 3 and clawed == 0 and under < 0.3: e.nerve = minf(e.nerve + 0.5 * CALMS * (2.0 if e.resting else 1.0), 1.0)
		else:
			var fort := posts[post[e.men[0]]].fort if post[e.men[0]] >= 0 else -1
			var worse := minf(float(near) / maxi(men_of(e.line, e.sec).size(), 1), 4.0) * PER_BUG + mini(clawed, 3) * CLAWED + under * PINNED
			if (cut[fort] == 1 if fort >= 0 else (e.sec == 0 or held[e.sec - 1] > e.line) and (e.sec == SECS - 1 or held[e.sec + 1] > e.line)): worse += ALONE
			for o: int in by[e.line][e.sec]: if posts[o].gun >= 0 and empty[posts[o].gun] == 1: worse += ALONE; break
			e.nerve -= 0.5 * nervy * worse * (1.3 if e.tired > WORN else 1.0) / e.grit
		if e.nerve > 0.0: continue
		if e.resting or e.stays or e.relieves >= 0 or e.line == LAST or h > LAST: e.nerve = 0.05; continue
		_run(t, e)

func _run(t: int, e: Team) -> void:
	e.ran = true; e.nerve = 0.0; e.since = clock; did["squads ran"] += 1; var from := pos[e.men[0]]; fled.append([clock, t, e.sec, e.line, e.men.size(), from.x, from.z]); if e.men.size() >= 3: battle.tell_nerve("ran", e.sec)
	if e.relief >= 0: teams[e.relief].relieves = -1; e.relief = -1
	_rally(e)
	for i in e.men: if state[i] == POST or state[i] == GO: _bolt(i, e, rng.randf() * 2.0)
	for u in teams.size():
		var o := teams[u]; if u == t or o.men.is_empty() or o.ran or o.resting or pos[o.men[0]].distance_to(from) > 45.0: continue
		o.nerve = maxf(o.nerve - nervy * SIGHT_OF / o.grit, 0.05)      # they do not run on the spot: that takes something of their own

## Where they get their breath back: two lines on, in the open behind the trench; from the last ones, behind the guns.
func _rally(e: Team) -> void:
	var c := Vector2.ZERO; for i in e.men: c += Vector2(pos[i].x, pos[i].z)
	c /= e.men.size(); var l := maxi(e.line, mini(held[sec_of(c.x)], LAST)) + 2; var x := clampf(c.x + rng.randf_range(-15, 15), 15.0 - plan.HALF, plan.HALF - 15.0)
	e.rally = Vector2(x, plan.z_at(l, x) + 9.0) if l <= LAST else Vector2(x, plan.z_at(LAST, x) + 45.0)

## Straight back over open ground, trench or no trench; only round the strongpoints.
func _bolt(i: int, e: Team, delay: float) -> void:
	free_(i); takes[i] = -1; var a := Vector2(pos[i].x, pos[i].z); var b := e.rally + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 4)); way[i] = PackedVector2Array([a.lerp(b, 0.35) + Vector2(rng.randf_range(-7, 7), 0)])
	for f in plan.forts:
		var q := Geometry2D.get_closest_point_to_segment(f.c, a, b); if q.distance_to(f.c) < 21.0 and a.distance_to(f.c) > 21.0: way[i] = PackedVector2Array([Vector2(f.c.x + (24.0 if q.x > f.c.x else -24.0), f.c.y)])
	way[i].append(b); walked[i] = 0.0; state[i] = GO; why[i] = FEAR; wait[i] = delay

## Those who ran. With the enemy on their heels they run on; when they have calmed down they go where they are needed.
func _breath(t: int, e: Team) -> void:
	var there := 0; for i in e.men: there += int(state[i] == POST)
	if there * 2 < e.men.size(): return
	var k := sec_of(e.rally.x); var c := int((e.rally.y + 500.0) / 8.0) * Horde.CW + int((e.rally.x + 450.0) / 8.0); var near := 0
	for b in range(-2, 2): for a in range(-1, 2): near += battle.horde.coarse[Horde.CW * Horde.CH + clampi(c + b * Horde.CW + a, 0, Horde.CW * Horde.CH - 1)]
	if (near > 3 or e.rally.y < plan.z_at(mini(held[k], LAST), clampf(e.rally.x, 1.0 - plan.HALF, plan.HALF - 1.0))) and e.rally.y < plan.z_at(LAST, clampf(e.rally.x, 1.0 - plan.HALF, plan.HALF - 1.0)) + 40.0:
		did["ran again"] += 1; e.line = mini(e.line + 1, LAST); _rally(e); for i in e.men: if state[i] == POST or state[i] == GO: _bolt(i, e, rng.randf())
		return
	e.nerve += CALMS
	if e.nerve < HEARTENED: return
	e.ran = false; did.rallied += 1; if e.men.size() >= 3: battle.tell_nerve("rallied", k)
	for i: int in e.men.duplicate(): if state[i] != DOWN: why[i] = HOLD; state[i] = POST; _settle(i)

func shaken(i: int) -> bool: return team[i] >= 0 and teams[team[i]].nerve < SHAKEN

# --- the crews of the mortars and the field guns

func serving(n: int) -> int:
	var c := crews[n]; var t := 0; if c.away or c.fight: return 0
	for i in c.men: t += int(i >= 0 and state[i] == POST)
	return t

func at_work(field: bool) -> int: return range(crews.size()).filter(func(n: int) -> bool: return crews[n].field == field and serving(n) > 0).size()

## They serve their gun until the swarm is on top of them, then take up their rifles. When the line in front of a mortar is lost its men leave it; the field guns have nothing behind them, and stay.
func _crews() -> void:
	for n in crews.size():
		var c := crews[n]; var s := c.spots[0]; var near := 0; var q := int((s.z + 500.0) / 8.0) * Horde.CW + int((s.x + 450.0) / 8.0)
		for b in range(-2, 3): for a in range(-2, 3): near += battle.horde.coarse[Horde.CW * Horde.CH + clampi(q + b * Horde.CW + a, 0, Horde.CW * Horde.CH - 1)]
		c.fight = near > 0; var left := c.men.filter(func(i: int) -> bool: return i >= 0).size()
		if left == 0 and not c.dead: c.dead = true; did["crews wiped out"] += 1; battle.tell_crew("dead", n, c)
		var lost := not c.field and held[c.sec] > c.line
		if lost != c.away and (lost or not c.fight):
			c.away = lost; if lost and left > 0: did["crews pulled back"] += 1; battle.tell_crew("away", n, c)
			for a in c.men.size():
				var i := c.men[a]; if i < 0: continue
				if lost: _walk_back(i, _spot(plan.dumps[clampi(int((s.x + plan.HALF) / 220.0), 0, plan.BATTERIES - 1)], 3.0, 7.0), BACK, rng.randf())
				else: _to_gun(i, c.spots[a])
		if c.away or c.fight or _turn % 10 != n % 10: continue
		for a in c.men.size():             # somebody from the camp takes a dead man's place
			if c.men[a] >= 0: continue
			var i := _spare(); if i < 0: break
			c.men[a] = i; crew_of[i] = n; c.dead = false; _to_gun(i, c.spots[a]); break
func _to_gun(i: int, at: Vector3) -> void: var p := Vector2(at.x, at.z); var l := _line_at(p); _walk_to(i, l, nearest(l, p), p, JOB)

# --- the officers, twice a second

## All of it at once; in the battle it is spread over the steps, each part still twice a second.
func command() -> void: for p in PARTS: _part_of(p)

func _part_of(p: int) -> void:
	if p == 0: _count(); _squads(); _nerves()
	elif p <= SECS:                  # an elif after a one-line if inside a one-line branch would belong to the inner if
		_sector(p - 1)
		if p <= fposts.size(): _fort(p - 1)
	elif p == SECS + 1: _turn += 1; _hands(); _crews()
	elif p == SECS + 2: _hurt(); _blocks(); _ammo()
	else: _camp()

func _count() -> void:
	var all := battle.horde.coarse; var n := Horde.CW * Horde.CH
	for l in LINES: for k in SECS:
		var t := 0
		for c in _cells[l][k]: t += all[n + c]
		bugs[l][k] = t

func _sector(k: int) -> void:
	var h := held[k]
	if h < LINES and push[k] < 0.0:
		var men := men_of(h, k); var need: int = NEED[h]; swamped[k] = swamped[k] + 1 if bugs[h][k] > men.size() * SWAMP else 0
		var cut := k > 0 and k < SECS - 1 and held[k - 1] > h and held[k + 1] > h      # both neighbours gone
		if h < LAST and clock > 5.0 and (men.size() < need * BREAK or (cut and men.size() < need * 0.7) or swamped[k] >= 3): _fall_back(k, men)
		elif h == LAST and men.is_empty():      # they never leave a strongpoint: it is lost when nobody in it is left
			if held.count(LINES) == 0 or range(SECS).all(func(o: int) -> bool: return o == k or fort_of(o) != fort_of(k) or held[o] < LINES): _note("broken", k, LAST)
			held[k] = LINES; fell[k] = clock
		elif men.size() < need * 0.8 and clock - asked[k] > 8.0: _help(k, h, need - men.size())
	var last := men_of(LAST, k)
	if h == LINES and Array(last).reduce(func(a: int, i: int) -> int: return a + int(state[i] == POST), 0) >= 8: held[k] = LAST; push[k] = -1.0      # retaken from the sector next door
	elif h < LAST and last.size() < 12 and bugs[LAST][k] <= 5 and clock - asked[k] > 8.0: _help(k, LAST, 10)      # a strongpoint is never left empty
	if held[k] > 0: _forward(k)
	if held[k] < LINES: _recrew(k); _relief(k); if (_turn + k) % 6 == 0: _ease(k)

func _note(what: String, k: int, l: int) -> void: log.append([clock, what, k, l]); battle.tell(what, k, l)

func _fall_back(k: int, men: PackedInt32Array) -> void:
	var l := held[k] + 1; held[k] = l; fell[k] = clock; _note("back", k, l); var n := 0
	for i in men:
		var o := -1                   # the next trench, or next door, or further back if they are full: nobody stays for want of a place
		for a in range(l, LINES): for s: int in [k, k - 1, k + 1]: if o < 0 and s >= 0 and s < SECS and (s == k or held[s] <= a): o = open_post(a, s, pos[i].x)
		if o >= 0: send(i, o, BACK, STAY if n % 4 == 3 else rng.randf() * 1.0)
		elif state[i] != GO: var b := tents.find(-1); if b >= 0: free_(i); _leave_team(i); tents[b] = i; _walk_back(i, plan.camp[b], BACK)      # nowhere left: back to the camp
		n += 1

func _help(k: int, l: int, want: int) -> void:
	var from := rested(mid(k)); var t: int = from[0] if from.size() else -1
	if t < 0:                              # nobody resting: a squad from further back, the deepest first; the next line only if it keeps one
		for d in range(LINES - 2, l, -1):
			var here := range(teams.size()).filter(func(n: int) -> bool: var e := teams[n]; return e.line == d and not e.resting and not e.ran and e.nerve > SHAKEN and not e.stays and absi(e.sec - k) <= 1 and e.men.size() >= 6 and e.relief < 0 and e.relieves < 0 and state[e.men[0]] == POST)
			if here.size() > (1 if d == l + 1 else 0): t = here[0]; break
	if t < 0 or want < 2: return
	asked[k] = clock; _up(t, l, k, HOLD)

func _forward(k: int) -> void:
	var l := held[k] - 1
	if push[k] < 0.0:
		if clock - fell[k] < REST or bugs[l][k] >= QUIET or (held[k] < LINES and bugs[held[k]][k] >= QUIET): return
		var squad := []; for t: int in rested(mid(k)).slice(0, 2): squad.append_array(teams[t].men)
		if held[k] < LINES: for i in men_of(held[k], k): if squad.size() < 18 and state[i] == POST and posts[post[i]].gun < 0 and men_of(held[k], k).size() > (24 if held[k] == LAST else 12): squad.append(i)
		if squad.size() < 12: return
		push[k] = clock; _note("forward", k, l)
		for i: int in squad: var o := open_post(l, k, mid(k) + rng.randf_range(-36, 36)); if o >= 0: _unhome(i); send(i, o, FORWARD, rng.randf() * 1.5)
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

func _unhome(i: int) -> void: if team[i] >= 0: var e := teams[team[i]]; if e.home >= 0: homes[e.home] = -1; e.home = -1

## Where each squad is, and how tired.
func _squads() -> void:
	for t in teams.size():
		var e := teams[t]; if e.men.is_empty(): if e.home >= 0: homes[e.home] = -1; e.home = -1
		if e.men.is_empty(): e.resting = false; continue
		var n := 0; var rest_ := 0; var ls := PackedInt32Array(); ls.resize(LINES); var fs := 0; var ks := PackedInt32Array(); ks.resize(SECS)
		for i in e.men: if state[i] == POST and post[i] >= 0: n += 1; var o := posts[post[i]]; rest_ += int(o.rest); fs += int(o.fort >= 0 and o.line < LAST); ls[o.line] += 1; ks[o.sec] += 1
		e.resting = n > 0 and rest_ * 2 > n; e.stays = fs * 2 > n
		if e.ran: continue
		if _turn % 4 == 0: for i in e.men: if state[i] == POST and post[i] < 0 and takes[i] < 0 and why[i] != JOB: _settle(i)
		if n == 0: continue
		for l in LINES: if ls[l] * 2 > n: e.line = l
		for k in SECS: if ks[k] > ks[e.sec]: e.sec = k
		if e.resting: e.tired = maxf(e.tired - 0.5 / RESTS, 0.0)
		elif e.line == held[e.sec] and not e.stays: e.tired = minf(e.tired + 0.5 / TIRES * (2.0 if bugs[e.line][e.sec] > 3 else 1.0), 2.0)

## When it is quiet, a fresh squad goes up and takes over man by man; the tired one goes to where it rested.
func _relief(k: int) -> void:
	var h := held[k]
	for t in teams.size():
		var e := teams[t]
		if e.relief >= 0:
			if e.sec != k: continue
			var f := teams[e.relief]; var coming := 0
			for i in f.men: coming += int(takes[i] >= 0)
			if coming > 0: continue
			f.relieves = -1; var q := e.home; e.relief = -1
			if men_of(h, k).size() - e.men.size() < NEED[mini(h, LAST)] * 0.4: homes[q] = -1; e.home = -1; continue      # the others never got here: stay
			did.relieved += 1
			for i: int in e.men.duplicate(): if state[i] == POST and post[i] >= 0 and not posts[post[i]].rest: _go_rest(i, q)
			continue
		if e.men.is_empty() or e.ran or e.resting or e.stays or e.relieves >= 0 or e.line != h or e.sec != k or push[k] >= 0.0 or bugs[h][k] > 5 or (e.tired < WORN and e.men.size() > LEAN): continue
		if clock - fell[k] < 10.0 or teams.any(func(o: Team) -> bool: return o.relief >= 0 and o.sec == k and o.line == h): continue      # one at a time
		var from := rested(mid(k), 0.35, 7); if from.is_empty(): continue
		var g: int = from[0]; var f := teams[g]; if f.home < 0: continue
		e.relief = g; f.relieves = t; e.home = f.home; homes[e.home] = t; f.home = -1; var n := 0
		var old := e.men.filter(func(i: int) -> bool: return state[i] == POST and post[i] >= 0)
		for i: int in f.men:
			if state[i] == DOWN: continue
			if n < old.size(): var o: int = post[old[n]]; free_(i); takes[i] = o; _walk_to(i, posts[o].line, posts[o].idx, Vector2(posts[o].at.x, posts[o].at.z), RELIEF, n * 0.5)
			else: var o := _place(h, k, pos[i].x); if o >= 0: send(i, o, HOLD, n * 0.5)
			n += 1

## Quiet again: squads that came up to help go back to rest, the most tired first. Two that have shrunk become one.
func _ease(k: int) -> void:
	var h := held[k]; if push[k] >= 0.0 or bugs[h][k] > 5 or clock - fell[k] < 15.0 or clock - asked[k] < 20.0: return
	for l in range(h, LINES):
		var here := range(teams.size()).filter(func(n: int) -> bool: var e := teams[n]; return e.men.size() > 0 and e.line == l and e.sec == k and not e.ran and not e.resting and not e.stays and e.relief < 0 and e.relieves < 0)
		here.sort_custom(func(a: int, b: int) -> bool: return teams[a].men.size() < teams[b].men.size())
		if here.size() > 1 and teams[here[0]].men.size() + teams[here[1]].men.size() <= 11:
			var a := teams[here[0]]; var b := teams[here[1]]; b.tired = (a.tired * a.men.size() + b.tired * b.men.size()) / (a.men.size() + b.men.size())
			for i in a.men: team[i] = here[1]; b.men.append(i)
			a.men.clear(); return
		var want: int = NEED[l] if l == h else START[l]
		var men := men_of(l, k).size(); var tired := -1
		for t: int in here: if men - teams[t].men.size() >= want * 0.7 and (tired < 0 or teams[t].tired > teams[tired].tired): tired = t
		if tired < 0 or men < want + 3: continue
		var q := -1; for a in homes.size(): if homes[a] < 0 and absf(rests[a * 10].at.x - mid(k)) < 150.0 and plan.reserve_line[a * 10] >= h and (q < 0 or plan.reserve_line[a * 10] < plan.reserve_line[q * 10]): q = a
		if q < 0: return
		homes[q] = tired; teams[tired].home = q
		for i: int in teams[tired].men.duplicate(): if state[i] == POST: _go_rest(i, q)
		return

func _go_rest(i: int, q: int) -> void:
	if q >= 0: for a in 10:
		var r_ := rests[q * 10 + a]; if r_.man < 0: send(i, posts.find(r_), HOLD, rng.randf()); return

## A man with nowhere to be: on the line held here, or back to where his squad rests.
func _settle(i: int) -> void:
	var k := sec_of(pos[i].x); var o := _place(mini(held[k], LAST), k, pos[i].x)
	if o >= 0: send(i, o, HOLD, rng.randf())
	elif team[i] >= 0: _go_rest(i, teams[team[i]].home)

## He is there: takes over the post, or whatever he came for.
func _there(i: int) -> void:
	state[i] = POST
	if takes[i] >= 0:
		var o := takes[i]; takes[i] = -1; why[i] = HOLD
		if posts[o].line < held[posts[o].sec]: _settle(i); return
		var was := posts[o].man; post[i] = o; pos[i] = posts[o].at
		posts[o].man = -1; if was >= 0: post[was] = -1
		posts[o].man = i; if was >= 0 and team[was] >= 0: _go_rest(was, teams[team[was]].home)
		if posts[o].gun >= 0: hp[i] = maxf(hp[i], TOUGH)
	elif post[i] >= 0: why[i] = HOLD; pos[i] = posts[post[i]].at
	elif why[i] == HURT: wait[i] = HEAL
	yaw[i] = (posts[post[i]].out if post[i] >= 0 else 0.0) + (fposmod(i * 0.618, 1.0) - 0.5) * 0.7

# --- behind the lines, twice a second

func _span(d: int, x: float) -> bool: return _ward(x) == d
func _ward(x: float) -> int: return clampi(int((x + plan.HALF) / 110.0), 0, plan.WARD - 1)      # whose forward dump and aid post
func _behind(d: int) -> int: return d * plan.BATTERIES / plan.WARD      # the rear one that supplies it

func _hands() -> void:
	for h in hands: if h.man >= 0: laden[h.man] = int(h.full)
	var hurt := []; var fetched := {}     # who needs a stretcher, and who has one coming
	for h in hands: if h.bearer and h.target >= 0: fetched[h.target] = true
	for m in MAX: if (state[m] == DOWN or (state[m] == GO and why[m] == HURT and _limping(m))) and not _lost(m): hurt.append(m)
	for h in hands:
		if h.runner and not _runs(h): continue
		if h.man < 0:                      # another man takes the job
			if _turn % 20 == 0: var n := _spare(); if n >= 0: h.man = n; h.stage = 2; h.full = false; _walk_back(n, _yard(h), JOB)
			continue
		var i := h.man
		if state[i] == GO:
			if h.hauler: continue
			if h.stage == 1 and not h.bearer and not _in_reach(h.target): h.stage = 2; h.target = -1; _walk_back(i, _yard(h), JOB)      # lost while he was on his way: he keeps the crate
			elif h.stage == 1 and h.bearer and (state[h.target] != DOWN or _lost(h.target)): h.stage = 2; h.target = -1; _walk_back(i, _yard(h), JOB)
			continue
		if idle and not h.bearer: continue
		if h.stage == 1:
			if h.bearer:
				if state[h.target] == DOWN: state[h.target] = CARRIED; h.full = true
			elif h.hauler: stock[h.dump] = minf(stock[h.dump] + 2.0, STOCK); h.full = false; did.hauled += 1
			else: _bring(h.target); h.full = false; did.crates += 1; did["run up by squads"] += int(h.runner)
			if h.runner: h.man = -1; h.stage = 0; h.target = -1; _settle(i); continue      # back to his squad
			h.stage = 2; _walk_back(i, _yard(h), JOB, 2.0); continue
		if h.stage == 2:
			h.stage = 0
			if h.bearer and h.full: _gone(h.target); did["carried back"] += 1; h.full = false; h.target = -1
		if h.hauler:
			if stock[h.dump] < STOCK - 1.0 and _forward_ok(h.dump): h.stage = 1; h.full = true; var p := plan.dumps[h.dump + plan.BATTERIES]; _walk_back(i, _spot(p, 2.0, 3.0), JOB, rng.randf() * 3.0)
		elif h.bearer:
			var best := -1; var bd := 1e9
			for m: int in hurt:
				if fetched.has(m) or not _span(h.dump, pos[m].x): continue
				if pos[m].distance_to(pos[i]) < bd: bd = pos[m].distance_to(pos[i]); best = m
			if best >= 0: fetched[best] = true; h.target = best; h.stage = 1; state[best] = DOWN; wait[best] = maxf(wait[best], LIES); var p := Vector2(pos[best].x, pos[best].z); var l := _line_at(p); _walk_to(i, l, nearest(l, p), p, JOB)
		else:
			var best := _wants(h.dump, 0.75)
			if h.runner and (best < 0 or (stock[h.dump] < 1.0 and _forward_ok(h.dump))): h.man = -1; _settle(i); continue
			if best >= 0 and (stock[h.dump] >= 1.0 or not _forward_ok(h.dump)):
				if _forward_ok(h.dump): stock[h.dump] -= 1.0
				h.target = best; h.stage = 1; h.full = true; var p := Vector2(plan.guns[best].pos.x, plan.guns[best].pos.z); var l := plan.guns[best].line; _walk_to(i, l, nearest(l, p), p + Vector2(0.8, 0.6), JOB)

## The gun a crate should go to: the emptiest, and among those the ones with the swarm in front of them first.
func _wants(d: int, low: float) -> int:
	var best := -1
	for g in ammo.size():
		var u := plan.guns[g]; if not _span(d, u.pos.x) or not _in_reach(g): continue
		if u.fort >= 0 and g != plan.forts[u.fort].guns[0]: continue      # one store for all six
		var a := cellar[u.fort] / CELLAR if u.fort >= 0 else ammo[g] / belt
		for o in hands: if not o.bearer and o.target == g and o.stage == 1: a += 1.0 / CELLAR if u.fort >= 0 else CRATE / belt
		if a > 0.95: continue
		if u.line > held[sec_of(u.pos.x)]: a += 0.2      # not in the fight yet
		if a < low: low = a; best = g
	return best

## A rifleman who is not in the fight and helps out: is he on it, or should one go?
func _runs(h: Hand) -> bool:
	if h.man >= 0:
		var i := h.man
		if state[i] < DOWN and state[i] != NONE and post[i] < 0 and takes[i] < 0 and why[i] == JOB and team[i] >= 0: return true
		h.man = -1; laden[i] = 0; h.stage = 0; h.target = -1; h.full = false; return false      # his squad is needed, or he is hit: he drops it
	h.stage = 0; h.target = -1; h.full = false
	if _turn % 4 != h.dump % 4 or (stock[h.dump] < 1.0 and _forward_ok(h.dump)) or _wants(h.dump, 0.3) < 0: return false
	var at_ := _yard(h); var best := -1; var bd := 160.0      # whoever is nearest of those not in the fight: riflemen on a line behind it, or resting
	for i in MAX:
		if state[i] != POST or post[i] < 0 or team[i] < 0 or takes[i] >= 0 or why[i] != HOLD or hp[i] < LIMP: continue
		var o := posts[post[i]]; if o.gun >= 0 or o.fort >= 0 or (not o.rest and o.line <= held[o.sec]) or teams[team[i]].relieves >= 0: continue
		var d := pos[i].distance_to(at_); if d < bd: bd = d; best = i
	if best >= 0: h.man = best; h.stage = 2; free_(best); _walk_back(best, at_, JOB)
	return false

## Can a carrier still get to this gun?
func _in_reach(g: int) -> bool: var u := plan.guns[g]; return cut[u.fort] == 0 and gone[u.fort] == 0 if u.fort >= 0 and u.line < LAST else u.line >= held[sec_of(u.pos.x)]
func _bring(g: int) -> void:
	var n := plan.guns[g].fort
	if n >= 0: cellar[n] = minf(cellar[n] + 1.0, CELLAR); return
	ammo[g] = minf(ammo[g] + CRATE, belt)

## Which guns have run out, and dumps the swarm has got to. Whoever stands behind an empty gun takes up his rifle.
func _ammo() -> void:
	for d in plan.WARD: if stock[d] > 0.0 and not _forward_ok(d) and bugs[2][sec_of(plan.dumps[d + plan.BATTERIES].x)] > 5: stock[d] = 0.0; did["dumps lost"] += 1; battle.tell_ammo("dump", sec_of(plan.dumps[d + plan.BATTERIES].x))
	for g in ammo.size():
		if ammo[g] > 0.0: empty[g] = 0; continue
		if empty[g]: continue
		empty[g] = 1; did["ran dry"] += 1; var n := plan.guns[g].fort; var k := n + 100 if n >= 0 else sec_of(plan.guns[g].pos.x)
		if clock - told.get(k, -99.0) > 30.0 and (n < 0 or plan.forts[n].guns.all(func(o: int) -> bool: return ammo[o] <= 0.0)): told[k] = clock; battle.tell_ammo("gun" if n < 0 else "strongpoint", k % 100)

## A wounded man on his way back who is out of the front trench and still has far to go: he sits down and waits for the stretcher.
func _limping(m: int) -> bool: return state[m] == GO and why[m] == HURT and pos[m].z > plan.z_at(mini(held[sec_of(pos[m].x)], LAST), pos[m].x) + 6.0 and pos[m].distance_to(plan.aid[_ward(pos[m].x) + plan.BATTERIES]) > 45.0
func _lost(m: int) -> bool: var p := Vector2(pos[m].x, pos[m].z); return _line_at(p) < held[sec_of(p.x)]

func _line_at(p: Vector2) -> int:
	var b := 0; for l in LINES: if absf(plan.z_at(l, p.x) - p.y) < absf(plan.z_at(b, p.x) - p.y): b = l
	return b

func _gone(i: int) -> void: free_(i); _leave_team(i); state[i] = NONE

## The wounded: whoever can walk goes by himself, whoever cannot lies there until he is fetched, or the trench is lost.
func _hurt() -> void:
	for i in MAX:
		if state[i] == DOWN:
			wait[i] -= 0.5; var p := Vector2(pos[i].x, pos[i].z); var l := _line_at(p); var k := sec_of(p.x)
			if wait[i] <= 0.0 or (l < held[k] and bugs[l][k] > 0): did["died waiting" if wait[i] <= 0.0 else "overrun"] += 1; _gone(i); lost_men += 1; battle.corpse(pos[i])
		elif state[i] == POST and why[i] == HURT:
			wait[i] -= 0.5
		elif state[i] == POST and team[i] >= 0 and hp[i] < LIMP and clock - bitten[i] > 3.0 and not _shut_in(i): _leave_team(i); free_(i); did["walked back"] += 1; _limp(i)

func _limp(i: int) -> void:
	var d := _ward(pos[i].x); _walk_back(i, _spot(plan.aid[d + plan.BATTERIES if _forward_ok(d) else _behind(d)], 2.0, 6.0), HURT)

## The next man for a squad: whoever has been patched up first, then the camp.
func _spare() -> int:
	for i in MAX: if state[i] == POST and why[i] == HURT and wait[i] <= 0.0: hp[i] = TOUGH; why[i] = HOLD; did["back in the fight"] += 1; return i
	for n in tents.size(): var i := tents[n]; if i >= 0 and state[i] == POST: tents[n] = -1; return i
	return -1

## Men wait in the camp until a squad needs them; new ones march in from the far edge of the land.
func _camp() -> void:
	for n in tents.size(): if tents[n] >= 0 and state[tents[n]] == NONE: tents[n] = -1
	if _turn % 6 == 0:
		var best := -1; var most := 2; var fill := 0
		for t in teams.size(): var e := teams[t]; if e.resting and e.home >= 0 and e.relieves < 0 and 10 - e.men.size() > most: most = 10 - e.men.size(); best = t
		if best < 0 and strength() <= FULL - 10:
			var q := -1; for a in homes.size(): if homes[a] < 0 and (q < 0 or plan.reserve_line[a * 10] < plan.reserve_line[q * 10]) and range(10).all(func(b: int) -> bool: return rests[a * 10 + b].man < 0): q = a
			if q >= 0:
				best = teams.find_custom(func(e: Team) -> bool: return e.men.is_empty() and e.relief < 0 and e.relieves < 0)
				if best < 0: _new_team(); best = teams.size() - 1
				var e := teams[best]; e.home = q; e.tired = 0.0; e.nerve = 1.0; e.ran = false; homes[q] = best; most = 10
		if best < 0:                       # nobody resting is short of men: the smallest squad in a quiet stretch of trench gets some
			most = 4
			for t in teams.size(): var e := teams[t]; if e.men.size() > 0 and not e.ran and not e.resting and not e.stays and e.relief < 0 and e.relieves < 0 and 10 - e.men.size() > most and e.line >= held[e.sec] and (e.line != LAST - 1 or held[e.sec] == e.line) and bugs[e.line][e.sec] <= 5: most = 10 - e.men.size(); best = t
			if best >= 0:
				var e := teams[best]
				for a in most:
					var o := _place(e.line, e.sec, mid(e.sec)); if o < 0: break
					var i := _spare(); if i < 0: break
					_join_team(i, best); send(i, o, HOLD, a * 0.5)
			best = -1
		if best >= 0 and (most < 10 or in_camp() >= 10):
			while fill < most:
				var i := _spare(); if i < 0: break
				_join_team(i, best); _go_rest(i, teams[best].home); if post[i] < 0: _leave_team(i); var b := tents.find(-1); if b >= 0: tents[b] = i
				if post[i] < 0: break
				fill += 1
	fresh -= 0.5
	if fresh > 0.0 or tents.count(-1) < 10: return
	fresh = FRESH; var x := rng.randf_range(-300, 300); var g := 0
	for n in tents.size():
		if tents[n] >= 0 or g >= 10: continue
		var i := _man(plan.at(Vector2(x + g % 2 * 1.4, 905.0 + g / 2 * 2.0))); if i < 0: return
		tents[n] = i; g += 1; _march(i, n)

## Fighting men: in the squads, at the front or resting.
func strength() -> int: return teams.reduce(func(a: int, t: Team) -> int: return a + t.men.size(), 0)
func in_camp() -> int: return Array(tents).filter(func(i: int) -> bool: return i >= 0 and state[i] == POST).size()
func lying() -> int: return state.count(DOWN)
func wounded() -> int: return range(MAX).filter(func(i: int) -> bool: return state[i] >= DOWN or (state[i] != NONE and why[i] == HURT)).size()

## Where a held trench runs into a lost one, a barricade goes up. Only to be seen so far: bugs do not notice it.
func _blocks() -> void:
	blocks.clear()
	for k in SECS - 1:
		if held[k] == held[k + 1]: continue
		var l := mini(held[k], held[k + 1]); var x := -plan.HALF + (k + 1) * plan.HALF * 2.0 / SECS; blocks.append([l, x, 1.0 if held[k] < held[k + 1] else -1.0])

# --- every step

func step(dt: float) -> void:
	clock += dt; tick -= dt; var hz := battle.horde; var blow := hz.blows(); var pelt := hz.pelt(); var whizz := hz.whizz()
	if tick <= 0.0 and _next >= PARTS: tick += 0.5; _next = 0
	var upto := PARTS if tick <= 0.0 else mini(int((0.5 - tick) / 0.4 * PARTS) + 1, PARTS)
	while _next < upto: _part_of(_next); _next += 1
	var cooler := exp(-dt / FADES); for k in heat.size(): heat[k] *= cooler
	_carry(dt); hz.men.clear(); var crew := PackedByteArray(); crew.resize(crewed.size()); var seen := hz.targets
	for i in MAX:
		if state[i] == NONE or state[i] >= DOWN: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var b := blow[i]
		if b > took[i]: owed[i] = minf(owed[i] + b - took[i], 4.0); took[i] = b
		if whizz[i] > _whizz[i]:
			if state[i] == POST: _heat(i, whizz[i] - _whizz[i]); var p := pinned(i); if rng.randf() < lerpf(DARTED, 1.0, p): ducks[i] = maxf(ducks[i], clock + DART_LOW + HELD_LOW * p); did["ducked"] += 1
			_whizz[i] = whizz[i]
		if pelt[i] > _pelt[i]:
			var hits := pelt[i] - _pelt[i]; _pelt[i] = pelt[i]; if ducks[i] > clock and rng.randf() < 0.5: hits = 0      # half of it goes over a man who is down
			if hits > 0: hp[i] -= hits * DART; bitten[i] = clock; _heat(i, 1.0); ducks[i] = maxf(ducks[i], clock + DART_LOW + HELD_LOW * pinned(i))
			if hits > 0 and hp[i] <= 0.0: did["shot by termagants"] += 1; _fall(i); if state[i] != GO: hz.men.append(Vector4(0, -90, 0, 0)); continue
		if owed[i] > 0.0:
			var hit := minf(owed[i], 4.0 * dt); owed[i] -= hit; hp[i] -= hit; bitten[i] = clock
			if hp[i] <= 0.0: _fall(i); if state[i] != GO: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var g := posts[post[i]].gun if state[i] == POST and post[i] >= 0 else -1
		if state[i] == GO: _go(i, dt)
		if (i + battle.steps) % 10 == 0 and ducks[i] <= clock and rng.randf() < pinned(i) * GO_DOWN * dt * 10.0: ducks[i] = clock + DART_LOW + rng.randf() * HELD_LOW
		if state[i] != POST: stuck[i] = 0
		else:
			var t := seen[i]; if t.w > 0.5 and Vector2(t.x - pos[i].x, t.z - pos[i].z).length() <= UP_AT: brave[i] = clock + FIGHTS
			if ducks[i] > clock or stuck[i]:
				var p := pinned(i); stuck[i] = int(p > (EASED if stuck[i] else 0.5))
				if stuck[i]: ducks[i] = maxf(ducks[i], clock + 0.3 + fposmod(i * 0.377, 1.0) * LINGERS)
		var low := head_down(i); var under := pinned(i) if low else 0.0; if low: lay[0] += dt; lay[1] += dt * float(under > 0.5)
		if g >= 0 and carry[g] > 0.0: hz.men.append(Vector4(pos[i].x, pos[i].y, pos[i].z, 0.5)); continue
		if g >= 0 and ammo[g] <= 0.0: dry[g] += dt; g = -1
		if g >= 0: crew[g] = 1; _gun(g, seen[i], dt * (lerpf(0.5, 0.25, under) if low else 1.0), (2.0 if shaken(i) else 1.0) * (lerpf(2.5, 4.0, under) if low else 1.0))
		elif crew_of[i] >= 0 and not (crews[crew_of[i]].fight and state[i] == POST): hz.men.append(Vector4(pos[i].x, pos[i].y, pos[i].z, 0.5)); continue      # at his gun: he looks after that, not at the enemy
		elif (state[i] == POST and why[i] != HURT and why[i] != FEAR) or why[i] == FORWARD:
			cool[i] -= dt
			if cool[i] <= 0.0 and not low: _rifle(i, seen[i])
		hz.men.append(Vector4(pos[i].x, pos[i].y, pos[i].z, 2.0 + g if g >= 0 else (0.5 if state[i] == GO and why[i] != FORWARD else 1.0)))
	if crew != crewed: crewed = crew; hz.guns_changed = true
	hz.guns.clear()
	for g in crewed.size(): var e := plan.guns[g].pos; hz.guns.append(Vector4(e.x, e.y, e.z, crewed[g])); hz.guns.append(Vector4(sin(gun_yaw[g]), -cos(gun_yaw[g]), Defence.ARC, plan.guns[g].yaw))
	for c in 113:
		var x := c * 8.0 - 450.0; var h := held[sec_of(x)]; var z := []; if absf(x) > plan.HALF + 10.0: hz.cols[c * 2] = Vector4.ONE * 5000.0; hz.cols[c * 2 + 1] = Vector4.ONE * 5000.0; continue      # nobody has dug there
		for l in LINES: z.append(plan.z_at(l, x))
		hz.cols[c * 2] = Vector4(z[0], z[1], z[2], z[3]); hz.cols[c * 2 + 1] = Vector4(z[4], z[h] if h < LINES else z[LAST] + 60.0, 0, 0)
	for n in plan.forts.size(): var f := plan.forts[n]; hz.forts[n] = Vector4(f.c.x, f.c.y, Defence.RING, inside(n).size())

func gun_of(i: int) -> int: return posts[post[i]].gun if state[i] == POST and post[i] >= 0 else -1
## A blow or shot of one of the big creatures; true if it was his last.
func hurt(i: int, d: float) -> bool:
	if state[i] != POST and state[i] != GO: return false
	hp[i] -= d; bitten[i] = clock; if hp[i] > 0.0: return false
	_fall(i); return true
## Fire coming in where he stands.
func _bay(i: int) -> int: return posts[post[i]].line * 113 + clampi(int((pos[i].x + 450.0) / 8.0), 0, 112) if state[i] == POST and post[i] >= 0 else -1
func _heat(i: int, n: float) -> void:
	var k := _bay(i); if k < 0: return
	heat[k] += n; if k % 113 > 0: heat[k - 1] += n * 0.5
	if k % 113 < 112: heat[k + 1] += n * 0.5
## 0 a stray shot or none, 1 steady fire: nobody can look over the edge there.
func pinned(i: int) -> float: var k := _bay(i); return smoothstep(FEW, HEAVY, heat[k]) if k >= 0 else 0.0
func head_down(i: int) -> bool:
	return ducks[i] > clock and state[i] == POST and brave[i] <= clock
## Something bursts there: heads down. How many.
func duck(at: Vector3, r: float, secs: float) -> int:
	var t := 0
	for i in MAX:
		if state[i] != POST or absf(pos[i].x - at.x) > r or pos[i].distance_to(at) > r: continue
		if t == 0: _heat(i, BURSTS)
		ducks[i] = maxf(ducks[i], clock + secs * rng.randf_range(0.7, 1.3) + HELD_LOW * pinned(i)); t += 1
		if team[i] >= 0 and fear: var e := teams[team[i]]; e.nerve = maxf(e.nerve - nervy * SHOT_AT / e.grit, minf(e.nerve, 0.05))
	return t

## A quarter of those who go down can still drag themselves back, a quarter must be fetched, half are dead.
func _fall(i: int) -> void:
	var job := -1; for h in hands.size(): if hands[h].man == i: job = h
	if job >= 0:
		var h := hands[job]; if h.bearer and h.full and h.target >= 0: _gone(h.target); lost_men += 1; did["died waiting"] += 1
		if h.bearer: lost_men += 1; battle.corpse(pos[i] + Vector3(1.2, 0, 0.6))
		h.man = -1; h.target = -1; h.stage = 0; h.full = false
	if crew_of[i] >= 0: var c := crews[crew_of[i]]; c.men[c.men.find(i)] = -1; crew_of[i] = -1; did["crewmen lost"] += 1
	if team[i] >= 0 and fear: var e := teams[team[i]]; e.nerve -= nervy * PER_MAN / e.grit
	var shut := _shut_in(i); free_(i); _leave_team(i); var n := tents.find(i); if n >= 0: tents[n] = -1
	var luck := rng.randf()
	if job < 0 and why[i] != HURT and luck < 0.25 and not shut: hp[i] = 3.0; owed[i] = 0.0; did["walked back"] += 1; _limp(i)
	elif job < 0 and luck < 0.5: state[i] = DOWN; wait[i] = LIES; hp[i] = 1.0; owed[i] = 0.0
	else: state[i] = NONE; lost_men += 1; battle.corpse(pos[i])

func _go(i: int, dt: float) -> void:
	if wait[i] > 0.0: wait[i] -= dt; return
	var w := way[i]; var left := (RUN if why[i] == BACK or why[i] == FORWARD or why[i] == FEAR else 2.7 if why[i] == HURT else JOG if why[i] == RELIEF or (why[i] == JOB and not laden[i]) else WALK) * dt; var p := Vector2(pos[i].x, pos[i].z); var h := int(walked[i])
	while left > 0.0 and h < w.size():
		var d := p.distance_to(w[h])
		if d <= left: p = w[h]; left -= d; h += 1
		else: var to := (w[h] - p) / d; p += to * left; left = 0.0; yaw[i] = lerp_angle(yaw[i], atan2(-to.x, -to.y), minf(8.0 * dt, 1.0))
	walked[i] = h
	if h >= w.size(): _there(i); return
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

func _gun(g: int, t: Vector4, dt: float, loose: float) -> void:
	var on := t.w > 0.5; if on and ammo[g] <= LOW and Vector2(t.x - plan.guns[g].pos.x, t.z - plan.guns[g].pos.z).length() > CLOSE: on = false; thrift += dt
	gun_cool[g] -= dt; var e := plan.guns[g].pos
	if on: gun_want[g] = plan.guns[g].yaw + clampf(wrapf(atan2(t.x - e.x, e.z - t.z) - plan.guns[g].yaw, -PI, PI), -Defence.ARC, Defence.ARC)
	gun_yaw[g] = move_toward(gun_yaw[g], gun_want[g], GUN_TURN * dt)
	if not on or absf(gun_yaw[g] - gun_want[g]) > 0.06: gun_cool[g] = maxf(gun_cool[g], 0.0); return
	while gun_cool[g] <= 0.0:
		gun_cool[g] += 1.0 / GUN_RATE; spent[g] += 1.0; ammo[g] = maxf(ammo[g] - 1.0, 0.0); if ammo[g] <= 0.0 and belt < 1e6: return
		var far := Vector2(t.x - e.x, t.z - e.z).length(); var a := gun_yaw[g] + rng.randfn(0, GUN_SPREAD * loose)
		var d := Vector3(sin(a) * far, t.y + rng.randf_range(0.5, 1.1) - e.y, -cos(a) * far).normalized(); battle.fire(e, d, reach(e, d, Defence.REACH + 15.0), PUNCH)

func _rifle(i: int, a: Vector4) -> void:
	if a.w < 0.5: cool[i] = 0.2; return
	cool[i] = RIFLE_EVERY * rng.randf_range(0.8, 1.2) * (1.6 if state[i] == GO else 1.0) * (1.0 + 0.25 * clampf(teams[team[i]].tired, 0.0, 1.5) if team[i] >= 0 else 1.0)      # a worn-out man is slower
	var bad := 1.0; if shaken(i): bad = 3.0; cool[i] *= 1.5      # shaking hands
	var o := pos[i] + Vector3(0, 1.35, -0.6); var t := Vector3(a.x + rng.randfn(0, 0.25 * bad), a.y + 0.85, a.z + 0.3 + rng.randfn(0, 0.25 * bad))
	var d := (t - o).normalized(); yaw[i] = atan2(-d.x, -d.z); battle.fire(o, d, reach(o, d, RIFLE_RANGE + 15.0), 0.0)

## For the screen: how full the guns are, 0 to 1, of a sector on a line, or (line -1) of a strongpoint with its store. -1 = no guns there.
func supply(l: int, k: int) -> float:
	var t := 0.0; var n := 0
	for g in ammo.size():
		var u := plan.guns[g]
		if (u.fort == k) if l < 0 else (u.fort < 0 and u.line == l and sec_of(u.pos.x) == k): t += ammo[g]; n += 1
	if n == 0: return -1.0
	return t / (n * belt) if l >= 0 else (t + cellar[k] * CRATE) / (n * belt + CELLAR * CRATE)
## Guns still on our side of the front with less than this share left.
func short(share_: float) -> int:
	var n := 0
	for g in ammo.size(): n += int(ammo[g] < belt * share_ and (_in_reach(g) or (plan.guns[g].fort >= 0 and gone[plan.guns[g].fort] == 0 and plan.guns[g].line < LAST)))
	return n

## For the screen: the worst nerve of the squads of a sector on a line, 1 if there are none.
func nerve_at(l: int, k: int) -> float: return teams.reduce(func(a: float, e: Team) -> float: return minf(a, e.nerve) if e.men.size() > 0 and not e.ran and not e.resting and e.line == l and e.sec == k else a, 1.0)
func running() -> int: return teams.filter(func(e: Team) -> bool: return e.ran and e.men.size() > 0).size()
func shaky() -> int: return teams.filter(func(e: Team) -> bool: return not e.ran and e.nerve < SHAKEN and e.men.size() > 0).size()

func count() -> int:
	var t := 0
	for s in state: t += int(s != NONE)
	return t
