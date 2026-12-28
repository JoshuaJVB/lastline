class_name Defence extends RefCounted
## The Guard looks at the land and works out its own defence. It is told nothing about rivers, only what can be seen from where, and where the trees stand.
## All numbers are ours: first guesses, sized after the closer spaced real trench systems (lines 50-100 m apart).

const LINES := 5             # front, three behind it, last
var HALF := 440.0          # m either side of the middle: the lines run off both edges of the land, there is a neighbour there
const COL := 10.0            # one decision every 10 m along the front
const EYE := 1.0             # a man on the firing step, above the ground before digging
const BUG := 1.0
const REACH := 210.0         # heavy stubber. Real tripod guns do 800 m and more, the Only War roleplaying game says 100: ours lies between, for a map this size
const ARC := 0.6             # rad either side
const CLEAR := 110.0         # m of trees felled ahead of the front trench. Not as far as the guns reach: woods further out stay the swarm's
const TIMBER := 6.0          # what a front trench with nothing but trees ahead of it costs: it would rather go where there is less to fell
var GUNS := [16, 14, 13, 4, 0]             # heavy stubbers per line; the last line has its strongpoints instead
var FORTS := [[2, 3], [LINES - 1, 4]]      # strongpoints: line, how many. Those on the third line stand opposite the gaps between those on the last
const PITS := 10             # places for a gun round the top of each, the first facing the enemy, then clockwise
const HOME := [0, 1, 9, 2, 8, 5]     # where its guns stand when nothing is happening: five for the front and the sides, one for the rear. The shader has places for 96 guns in all
const MOUND := 2.0           # m they are raised
const RING := 11.5           # m from the middle to the trench round it
const BELT := 7.0            # m from that trench to the wire
var DEEPEST := 60.0       # m, as far back as the last line may go: the artillery stands behind it
var TUBES := 12
const MARKED := 150.0        # m ahead of the front trench the mortars are laid on in advance
var BATTERIES := 4         # of four guns each
var FRONT := Vector2(-276, -162)      # z: between these the front trench looks for its place
var WARD := 8                 # forward dumps and aid posts, one of each for so much of the front
var SECS := 12                # sectors, each with an officer of its own: Garrison
var APART := 110.0           # m between supply trenches
var SUPPLY := 6            # wide trenches from the third line to the road behind the guns
const TOP := -488.0          # where the grid of ground to be covered begins
const TG := 6.0              # grid of ground to be covered

class Gun:
	var pos: Vector3
	var yaw: float           # 0 = straight at the enemy
	var line: int
	var fort := -1
	var pit := 0
	var s := -1             # its stretch
	var sees := PackedInt32Array()
class Bay:                   # a side trench behind a line, shaped like a T: a passage and a place to rest, for crates or for the wounded
	var kind: String; var line: int; var idx: int; var path: PackedVector2Array; var a: Vector2; var b: Vector2; var mid: Vector2; var out: Vector2
class Fort:                  # a raised strongpoint: guns on top, a trench round it. Its line runs through the southern half of that trench
	var line: int; var guns: Array[int] = []; var face := 0.0; var near: Array[int] = []; var kept := false      # face: where the enemy comes from; near: the stretches it stands beside, or is; kept: it is the last there is, held by the stretches themselves
	var c: Vector2; var ring: PackedVector2Array; var west: int; var east: int; var stair: int; var view := 0.0; var flat := 0.0      # ring: the northern half, west to east; the others: where on its line they are; view: share of the ground round it that it sees, and that a trench there would
class Stretch:               # as much trench as one officer looks after. All that the men know of the ground
	var mid: Vector2; var face := Vector2(0, -1); var stage: int; var sec := 0; var place := 0; var fort := -1      # stage: how far back it lies; place: which position; fort: it is this strongpoint
	var side: Array[int] = []; var back: Array[int] = []; var ahead: Array[int] = []; var after: Array[int] = []      # beside it; behind it, the first is the one to fall back to; given up before it comes to this one; where its men look for a place, in this order
	var same: Array[int] = []    # they share one strongpoint, this one included
	var need: int; var start: int; var cells := PackedInt32Array(); var spare := false; var path := PackedVector2Array()      # men it wants while it holds, and at the start; 8 m cells in and beside it; spare: nearly empty, to fall back into
class Ward:                  # a part of the ground with dumps and aid posts of its own
	var fwd: int; var rear: int; var guards: Array[int] = []; var home: int      # which ones; the front one is used as long as these stretches hold; where it lies
class Spot:                  # a place a gun could stand
	var pos: Vector3
	var line: int
	var cells := PackedInt32Array()
	var yaws := PackedFloat32Array()
	var into := PackedByteArray()       # 1 = in or just behind the line before it
	var value := 0.0         # the best it can add now, and turned which way
	var turn := 0.0

var land: Land
var lines: Array[PackedVector2Array] = []    # front to last: dug path, a point a metre
var links: Array[PackedVector2Array] = []
var link_from: Array[int] = []               # line it starts at
var dug: Array[PackedVector2Array] = []
var guns: Array[Gun] = []
var mortars: Array[Vector3] = []
var artillery: Array[Vector3] = []           # field guns, battery after battery
var dumps: Array[Vector3] = []               # ammunition, one per 220 m of front
var aid: Array[Vector3] = []                 # where the wounded go
var camp: Array[Vector3] = []                # places for the men who are next, ten by ten
var marks: Array[Vector3] = []               # ground the mortars are laid on: no gun sees it
var men: Array[Vector3] = []
var reserve: Array[Vector3] = []
var reserve_line := PackedInt32Array()
var wire: Array[PackedVector2Array] = []
var dams: Array[Vector2] = []                # where a line crosses a bed: a bank instead of a trench
var stumps: Array[Vector3] = []
var tw := 0
var th := 0
var weight := PackedFloat32Array()           # how much a cell matters
var cover := PackedInt32Array()              # guns that can hit it
var road: PackedVector2Array                 # the track in the hidden country behind the guns; men find their way on it as on a line
var ways: Array[PackedVector2Array] = []     # the lines and the road
var wide := PackedByteArray()                # per link: 1 = a supply trench
var bays: Array[Bay] = []
var forts: Array[Fort] = []
var _raw: Array[PackedVector2Array] = []
var stretches: Array[Stretch] = []
var stretches_wide := 0                      # so many beside each other on every line; 0 = no such order
var reserve_at := PackedInt32Array()         # their stretch
var wards: Array[Ward] = []
var bays_n := LINES * 113                    # pieces of trench that fire is counted on

func at(p: Vector2, up := 0.0) -> Vector3: return Vector3(clampf(p.x, -447, 447), land.ground(p.x, p.y) + up, p.y)
func cell_pos(k: int) -> Vector2: return Vector2(-HALF + (k % tw + 0.5) * TG, TOP + (k / tw + 0.5) * TG)

func plan(l: Land) -> void:
	land = l
	_line(0, func(x: float) -> Vector2: return FRONT, _front_cost, 9.0)
	var grown := land.wood.duplicate(); _fell(func(d: float, _p: Vector2) -> bool: return d > -CLEAR, grown)       # judged as if it were all felled
	for i in range(1, LINES):
		var far := DEEPEST - (LINES - 1 - i) * 42.0      # leaves room for the lines still to come
		_line(i, func(x: float) -> Vector2: var z := z_at(i - 1, x); var to := minf(z + 76.0, far); return Vector2(minf(z + 42.0, to - 12.0), to), _second_cost.bind(i - 1) if i < LINES - 1 else _last_cost.bind(i - 1), 7.0 if i < LINES - 1 else 5.0)
		for w: Array in FORTS: if w[0] == i: _sites(i, w[1])
	forts.sort_custom(func(a: Fort, b: Fort) -> bool: return a.c.x < b.c.x); land.wood = grown.duplicate(); _fell(_in_the_way, grown)
	_line(LINES, func(x: float) -> Vector2: var z := z_at(LINES - 1, x); return Vector2(z + 62.0, z + 130.0), _road_cost, 4.0)
	_supply(); for i in LINES - 1: _links(i)
	for i in LINES: lines.append(_bays(_raw[i], [1.6, 1.4, 1.2, 1.0, 0.8][i], [9.0, 10.0, 12.0, 14.0, 16.0][i]))
	_rings(); road = _bays(_raw[LINES], 0.0, 10.0); ways.assign(lines); ways.append(road)
	_stumps(); _guns(); _mortars(); _batteries(); _rear(); _wire(); _dig(); _measure(); _people(); _parts()

## Height of a line at x (its undug middle).
func z_at(i: int, x: float) -> float:
	var r := _raw[i]; var f := clampf((x + HALF) / COL, 0.0, r.size() - 1.001); return lerpf(r[int(f)].y, r[int(f) + 1].y, f - int(f))

## Best path through a grid of choices: each step costs what the place costs plus how far it bends.
func _best(cost: Array, step: float, bend: float) -> PackedInt32Array:
	var n := cost.size(); var m: int = cost[0].size(); var sum := [cost[0].duplicate()]; var from := [[]]
	for c in range(1, n):
		var s := []; var f := []
		for a in m:
			var b := 1e9; var bi := 0
			for o in range(maxi(a - 3, 0), mini(a + 4, m)):
				var v: float = sum[c - 1][o] + bend * pow((a - o) * step / COL, 2.0)
				if v < b: b = v; bi = o
			s.append(b + cost[c][a]); f.append(bi)
		sum.append(s); from.append(f)
	var out := PackedInt32Array(); out.resize(n); var e := 0
	for a in m: if sum[n - 1][a] < sum[n - 1][e]: e = a
	for c in range(n - 1, -1, -1): out[c] = e; if c > 0: e = from[c][e]
	return out

func _line(_i: int, window: Callable, price: Callable, bend: float) -> void:
	var cols := int(HALF * 2.0 / COL) + 1; var rows := 15; var cost := []; var zs := []
	for c in cols:
		var x := -HALF + c * COL; var w: Vector2 = window.call(x); var a := []; var z := []
		for r in rows: z.append(lerpf(w.x, w.y, r / (rows - 1.0))); a.append(price.call(Vector2(x, z[r])))
		cost.append(a); zs.append(z)
	var pick := _best(cost, 6.0, bend); var out := PackedVector2Array()
	for c in cols: out.append(Vector2(-HALF + c * COL, zs[c][pick[c]]))
	for k in 2:                 # take the corners off
		var q := out.duplicate()
		for c in range(1, cols - 1): q[c].y = out[c].y * 0.5 + (out[c - 1].y + out[c + 1].y) * 0.25
		out = q
	_raw.append(out)

func _steep(p: Vector2) -> float: return Vector2(land.ground(p.x + 2, p.y) - land.ground(p.x - 2, p.y), land.ground(p.x, p.y + 2) - land.ground(p.x, p.y - 2)).length() * 0.25

## The front looks for ground that sees the approaches, near ones most: what hides close by is what kills you.
func _front_cost(p: Vector2) -> float:
	var e := at(p, EYE); var got := 0.0; var all := 0.0; var trees := 0.0
	for r: float in [15.0, 30.0, 45.0, 60.0, 80.0, 100.0]:
		for a in range(-3, 4):
			var q := p + Vector2(sin(a * 0.3), -cos(a * 0.3)) * r; var w := 1.6 - r * 0.01; all += w; trees += w * float(land.in_wood(q.x, q.y))
			if land.sees(e, at(q, BUG)): got += w
	return 10.0 * (1.0 - got / all) + 8.0 * _steep(p) + TIMBER * trees / all + (3.0 if land.in_wood(p.x, p.y) else 0.0)

func _seen_from_enemy(p: Vector2) -> float:
	var n := 0; var z := z_at(0, clampf(p.x, -HALF, HALF))
	for a in range(-2, 3): for d: float in [45.0, 95.0]: n += int(land.sees(at(Vector2(p.x + a * 28.0, z - d), 1.6), at(p, 1.0)))
	return n / 10.0

## Each line behind must be able to shoot into the one before it once that is lost, and be seen by the enemy as little as that allows.
func _second_cost(p: Vector2, i: int) -> float:
	var e := at(p, EYE); var hit := 0
	for a in range(-4, 5): var x := clampf(p.x + a * 9.0, -HALF, HALF); hit += int(land.sees(e, at(Vector2(x, z_at(i, x)), 0.2)))
	return 9.0 * (1.0 - hit / 9.0) + 4.0 * _seen_from_enemy(p) + 6.0 * _steep(p)

func _last_cost(p: Vector2, i: int) -> float:
	var e := at(p, EYE); var hit := 0
	for a in range(-2, 3): var x := clampf(p.x + a * 14.0, -HALF, HALF); hit += int(land.sees(e, at(Vector2(x, z_at(i, x)), 0.2)))
	return 4.0 * (1.0 - hit / 5.0) + 8.0 * _seen_from_enemy(p) + 6.0 * _steep(p)

## The road runs where the enemy cannot look: low, flat, dry, clear of the trees.
func _road_cost(p: Vector2) -> float:
	var over := land.sees(at(Vector2(p.x, z_at(2, clampf(p.x, -HALF, HALF))), EYE), at(p, 1.5))
	return 8.0 * _seen_from_enemy(p) + 3.0 * float(over) + 6.0 * _steep(p) + 0.12 * land.ground(p.x, p.y) + (4.0 if land.in_wood(p.x, p.y) else 0.0)

## Supply trenches: from the third line through the two behind it to the road, on the least watched ground, between the strongpoints. Three links each, end to end.
func _supply() -> void:
	for n in SUPPLY:
		var mid := (n - (SUPPLY - 1) * 0.5) * APART; var cost := []; var zs := []; var rows := 8
		for g in 3: for k in rows + int(g == 2):
			var row := []; var zr := []
			for o in 21:
				var x := clampf(mid + (o - 10) * 4.0, -HALF + 6.0, HALF - 6.0); var p := Vector2(x, lerpf(z_at(2 + g, x), z_at(3 + g, x), float(k) / rows)); zr.append(p); var close := _fort_near(p)
				row.append((30.0 if close < RING + 12.0 else 0.0) + 2.0 * _seen_from_enemy(p) + 5.0 * _steep(p) + absf(o - 10) * 0.03 + (7.0 if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.05 else 0.0) + (3.0 if land.in_wood(p.x, p.y) else 0.0))
			cost.append(row); zs.append(zr)
		var pick := _best(cost, 4.0, 0.8)
		for g in 3:
			var path := PackedVector2Array(); for k in rows + 1: path.append(zs[g * rows + k][pick[g * rows + k]])
			links.append(_bays(path, 1.6, 13.0)); link_from.append(2 + g); wide.append(1)

## Ways back: the least watched routes between two lines, spread along the front.
func _links(i: int) -> void:
	var found := []
	var x := -HALF + 20.0
	while x <= HALF - 20.0:
		var a := z_at(i, x); var n := 8; var cost := []
		for k in n:
			var row := []
			for o in 9:
				var p := Vector2(x + (o - 4) * 4.0, lerpf(a, z_at(i + 1, x), k / (n - 1.0)))
				row.append(3.0 * _seen_from_enemy(p) + 5.0 * _steep(p) + absf(o - 4) * 0.1 + (4.0 if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.3 else 0.0))
			cost.append(row)
		var pick := _best(cost, 4.0, 0.6); var path := PackedVector2Array(); var sum := 0.0
		for k in n: path.append(Vector2(x + (pick[k] - 4) * 4.0, lerpf(a, z_at(i + 1, x), k / (n - 1.0)))); sum += cost[k][pick[k]]
		path[0].y = z_at(i, clampf(path[0].x, -HALF, HALF)); path[n - 1].y = z_at(i + 1, clampf(path[n - 1].x, -HALF, HALF))
		if Array(path).all(func(q: Vector2) -> bool: return _fort_near(q) > RING + 8.0): found.append([sum, path])      # none may come out on a strongpoint
		x += 10.0
	found.sort_custom(func(p, q): return p[0] < q[0]); var taken: Array[float] = []; var most := roundi((19 if i < 2 else 9) * HALF / 440.0)
	if i >= 2: for n in SUPPLY: taken.append(links[n * 3 + i - 2][links[n * 3 + i - 2].size() / 2].x); most += 1
	for f in found:
		var mid: float = f[1][4].x; var ok := true
		for t in taken: ok = ok and absf(t - mid) > 44.0
		if ok and taken.size() < most: taken.append(mid); links.append(_bays(f[1], 2.4, 7.0)); link_from.append(i); wide.append(0)

## A dug trench is never straight: every few metres it steps aside, so one gun or shell cannot clear it.
func _bays(raw: PackedVector2Array, wide: float, every: float) -> PackedVector2Array:
	var cv := Curve2D.new()
	for i in raw.size():
		var t := (raw[mini(i + 1, raw.size() - 1)] - raw[maxi(i - 1, 0)]) / 6.0; cv.add_point(raw[i], -t, t)
	cv.bake_interval = 1.0; var out := PackedVector2Array(); var l := cv.get_baked_length(); var s := 0.0
	while s <= l:
		var p := cv.sample_baked(s); var d := (cv.sample_baked(minf(s + 1.0, l)) - cv.sample_baked(maxf(s - 1.0, 0.0))).normalized()
		var f := fposmod(s / every, 2.0); var side := clampf((absf(f - 1.0) - 0.5) * 3.2, -1.0, 1.0) * smoothstep(0.0, 6.0, s) * smoothstep(0.0, 6.0, l - s)
		var q := p + d.orthogonal() * side * wide
		if out.size(): for k in range(1, ceili(out[-1].distance_to(q) / 1.1)): out.append(out[-1].move_toward(q, 1.0))      # no gaps where it steps aside
		out.append(q); s += 1.0
	return out

func near_line(p: Vector2, i: int) -> float: return p.y - z_at(i, clampf(p.x, -HALF, HALF))

## Felled: everything the guns could otherwise reach ahead of the front trench, and everything between the lines: once a trench is lost, the next one needs a clear view too.
func _in_the_way(d: float, p: Vector2) -> bool: return (d > -CLEAR and near_line(p, LINES - 1) < 6.0) or _fort_near(p) < 70.0

## The Guard needs timber and a view.
func _fell(which: Callable, grown: PackedByteArray) -> void:
	for k in grown.size():
		if grown[k] == 0: continue
		var p := Vector2(k % Field.GW * 2.0 - 449.0, k / Field.GW * 2.0 - 499.0)
		if which.call(near_line(p, 0), p): land.wood[k] = 0

func _stumps() -> void:
	var keep: Array[Vector3] = []
	for t in land.trees:
		var c := int((t.z + 500) / 2) * Field.GW + int((t.x + 450) / 2); var gone := land.wood[c] == 0; var p := Vector2(t.x, t.z)
		for l in lines + links: if not gone: for k in range(0, l.size(), 3): if l[k].distance_squared_to(p) < 16.0: gone = true; break
		if gone: stumps.append(t); land.wood[c] = 0
		else: keep.append(t)
	land.trees = keep

## Guns go one at a time where each adds the most. Ground the front trench sees badly counts for more, and for guns in the second line, so does the front trench.
func _guns() -> void:
	tw = int(HALF * 2.0 / TG); th = int((DEEPEST - TOP) / TG) + 1; weight.resize(tw * th); cover.resize(tw * th)
	var eyes: Array[Vector3] = []
	for x in range(int(10 - HALF), int(HALF) - 9, 20): eyes.append(at(Vector2(x, z_at(0, x)), EYE))
	for k in tw * th:
		var p := cell_pos(k); var d := near_line(p, 0)
		if d < 5.0 - REACH or near_line(p, LINES - 1) > -4.0: continue
		if near_line(p, 1) > -4.0: weight[k] = 1.5; continue
		var n := 0; var got := 0
		for e in eyes: if absf(e.x - p.x) < 70.0: n += 1; got += int(land.sees(e, at(p, BUG)))
		weight[k] = (1.0 + 3.0 * (1.0 - float(got) / maxf(n, 1))) * (1.0 + 0.6 * smoothstep(-70.0, -10.0, d))
	var spots: Array[Spot] = []
	for i in LINES - 1:
		for x in range(int(8 - HALF), int(HALF) - 7, 8):
			var s := Spot.new(); var p := Vector2(x, z_at(i, x)); s.pos = at(p, EYE + 0.1); s.line = i
			if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] <= 0.3 and _fort_near(p) > RING + 4.0: spots.append(s)
	var job := WorkerThreadPool.add_group_task(func(n: int) -> void: _look(spots[n]), spots.size()); WorkerThreadPool.wait_for_group_task_completion(job)
	var which := PackedInt32Array()
	for i in LINES: for g: int in GUNS[i]: which.append(i)
	for i in which:
		var best := 0.0; var bs: Spot; var by := 0.0; var mine := spots.filter(func(s: Spot) -> bool: return s.line == i)
		var job2 := WorkerThreadPool.add_group_task(func(n: int) -> void: _worth(mine[n], i), mine.size()); WorkerThreadPool.wait_for_group_task_completion(job2)
		for s: Spot in mine: if s.value > best: best = s.value; bs = s; by = s.turn
		if bs == null: continue
		var gun := Gun.new(); gun.pos = bs.pos; gun.yaw = by; gun.line = i
		for c in bs.cells.size(): if absf(bs.yaws[c] - by) <= ARC: gun.sees.append(bs.cells[c]); cover[bs.cells[c]] += 1
		guns.append(gun)
	var first := guns.size()
	for n in forts.size(): for g: int in HOME:
		var gun := Gun.new(); gun.line = forts[n].line; gun.fort = n; set_up(gun, g); forts[n].guns.append(guns.size()); guns.append(gun)
	var job3 := WorkerThreadPool.add_group_task(func(n: int) -> void: _all_round(guns[first + n]), guns.size() - first); WorkerThreadPool.wait_for_group_task_completion(job3)
	for g in guns.slice(first): for c in g.sees: cover[c] += 1

func pit_yaw(p: int) -> float: return wrapf(p * TAU / PITS, -PI, PI)
func pit_at(n: int, p: int, r: float) -> Vector2: return forts[n].c + Vector2(sin(pit_yaw(p)), -cos(pit_yaw(p))) * r
func stair(_n: int) -> Vector2: return STAIR      # which way out of it
func set_up(g: Gun, pit: int) -> void: g.pit = pit; g.yaw = pit_yaw(pit); g.pos = at(pit_at(g.fort, pit, 5.2), EYE + 0.1)

func _all_round(g: Gun) -> void:
	for k in weight.size():
		if weight[k] <= 0.0: continue
		var v := cell_pos(k) - Vector2(g.pos.x, g.pos.z); var l := v.length()
		if l < REACH and l > 5.0 and absf(wrapf(atan2(v.x, -v.y) - g.yaw, -PI, PI)) <= ARC and land.sees(g.pos, at(cell_pos(k), BUG)): g.sees.append(k)

func _worth(s: Spot, i: int) -> void:
	s.value = 0.0; var crowd := 1.0
	for o in guns: if o.line == i: crowd *= smoothstep(12.0, 45.0, o.pos.distance_to(s.pos))
	if crowd <= 0.0: return
	var turns := [-0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 0.9]; var sum := PackedFloat32Array(); sum.resize(7)
	for c in s.cells.size():
		var k := s.cells[c]; var w: float = weight[k] * (1.0 if cover[k] == 0 else 0.45 if cover[k] == 1 else 0.15 if cover[k] == 2 else 0.05)
		if i > 0: w *= 5.0 if s.into[c] else 0.4
		var y := s.yaws[c]
		for t in 7: if absf(y - turns[t]) <= ARC: sum[t] += w
	for t in 7: if sum[t] * crowd > s.value: s.value = sum[t] * crowd; s.turn = turns[t]

## What a gun standing here could hit. Only reads, so many can be worked out at once.
func _look(s: Spot) -> void:
	var p := Vector2(s.pos.x, s.pos.z); var i0 := maxi(int((p.x - REACH + HALF) / TG), 0); var j0 := maxi(int((p.y - REACH - TOP) / TG), 0)
	for j in range(j0, mini(int((p.y + 10.0 - TOP) / TG) + 1, th)): for i in range(i0, mini(int((p.x + REACH + HALF) / TG) + 1, tw)):
		var k := j * tw + i
		if weight[k] <= 0.0: continue
		var q := cell_pos(k); var v := q - p; var l := v.length()
		if l > REACH or l < 5.0 or v.y > 2.0: continue
		var a := atan2(v.x, -v.y)
		if absf(a) < 1.6 and land.sees(s.pos, at(q, BUG)): s.cells.append(k); s.yaws.append(a); var d := near_line(q, s.line - 1) if s.line > 0 else 0.0; s.into.append(int(s.line > 0 and d > -7.0 and d < 40.0))

## Field guns stand by fours behind the last line, side by side on flat ground.
func _batteries() -> void:
	for b in BATTERIES:
		var mid := -HALF + (b + 0.5) * HALF * 2.0 / BATTERIES; var best := 1e9; var bx := mid; var bd := 22.0
		for x in range(int(mid) - 90, int(mid) + 91, 6): for d: float in [16.0, 22.0, 28.0]:
			var bad := absf(x - mid) * 0.01
			for g in 4:
				var p := Vector2(x + (g - 1.5) * 13.0, z_at(LINES - 1, clampf(x + (g - 1.5) * 13.0, -HALF, HALF)) + d); bad += _steep(p) * 6.0 + (9.0 if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.05 or land.in_wood(p.x, p.y) else 0.0)
				for m in mortars: if Vector2(m.x, m.z).distance_to(p) < 13.0: bad += 5.0
				bad += 40.0 * _in_trench(p, 6.0)
			if bad < best: best = bad; bx = x; bd = d
		for g in 4: var x := bx + (g - 1.5) * 13.0; artillery.append(at(Vector2(x, z_at(LINES - 1, clampf(x, -HALF, HALF)) + bd)))

## Side trenches behind the third line for the squads that rest, the crates and the wounded; behind the last line for squads. The big dumps, the tents and the camp lie by the road.
func _rear() -> void:
	for r: Array in [[2, 4], [3, 9], [4, 9]]: var c := maxi(roundi(r[1] * HALF / 440.0), 1); for k in c: _bay("rest", r[0], ((k + 0.5) / c - 0.5) * HALF * 2.0, 85.0, 13.0)
	for b in BATTERIES:
		var foot: float = links[mini([0, 2, 3, 5][b], SUPPLY - 1) * 3 + 2][-1].x      # where a supply trench comes out
		for what: Array in [[dumps, foot - 17.0], [aid, foot + 19.0]]: what[0].append(at(_flat(what[1], 24.0, 6.0, 24.0, 9.0)))
	for b in WARD:                       # the rear ones come first, one to a battery, then these, one for every 110 m
		var mid := -HALF + (b + 0.5) * HALF * 2.0 / WARD
		for what: Array in [[dumps, mid - 22.0, "ammo", 8.0], [aid, mid + 22.0, "aid", 11.0]]: var y := _bay(what[2], 2, what[1], 80.0, what[3]); what[0].append(at(y.mid))
	var rows := roundi(HALF / 22.0)
	for g in rows: var p := _flat(-HALF + (g + 0.5) * HALF * 2.0 / rows, 14.0, 34.0, 64.0, 8.0); for a in 10: camp.append(at(p + Vector2(a % 5 * 1.8 - 3.6, a / 5 * 2.0)))

func _in_trench(p: Vector2, r: float) -> float:
	var n := 0
	for a in 9: var q := p + (Vector2.from_angle(a * TAU / 8.0) * r if a else Vector2.ZERO); n += int(_dug.has(Vector2i((q / 3.0).floor())))
	return n / 9.0

func _mark(w: PackedVector2Array) -> void: for q in w: for o: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]: _dug[Vector2i(((q + o) / 3.0).floor())] = true

func _bay(kind: String, i: int, x: float, slack: float, long: float) -> Bay:
	var l := lines[i]; var best := 1e9; var y: Bay
	for k in range(8, l.size() - 8, 3):
		if absf(l[k].x - x) > slack or absf(l[k].x) > HALF - 9.0: continue
		var t := (Vector2(l[k].x + 8.0, z_at(i, l[k].x + 8.0)) - Vector2(l[k].x - 8.0, z_at(i, l[k].x - 8.0))).normalized(); var o := Vector2(-t.y, t.x); var mid := l[k] + o * 9.0; var bad := absf(l[k].x - x) * 0.03
		var spots := [l[k] + o * 5.0, l[k] + o * 7.0]; for f in 9: for u: float in [-2.0, 0.0, 2.5]: spots.append(mid + t * (f / 8.0 - 0.5) * (long + 6.0) + o * u)
		for q: Vector2 in spots:
			bad += _steep(q) * 0.8 + (6.0 if _dug.has(Vector2i((q / 3.0).floor())) else 0.0) + (4.0 if land.bed_kind[int(q.y + 500) * Field.W + int(q.x + 450)] > 0.05 or land.in_wood(q.x, q.y) else 0.0)
			for m in mortars + artillery: if Vector2(m.x, m.z).distance_to(q) < 8.0: bad += 2.0
		if bad < best: best = bad; y = Bay.new(); y.kind = kind; y.line = i; y.idx = k; y.mid = mid; y.out = o; y.a = mid - t * long * 0.5; y.b = mid + t * long * 0.5; y.path = PackedVector2Array(); for d in 10: y.path.append(l[k] + o * d)
	worst_bay = maxf(worst_bay, best); bays.append(y); _mark(y.path); _mark(_bar(y)); return y
var worst_bay := 0.0

func _bar(y: Bay) -> PackedVector2Array:
	var w := PackedVector2Array(); var n := int(y.a.distance_to(y.b))
	for k in n + 1: w.append(y.a.lerp(y.b, float(k) / n))
	return w
## The side trench this point lies in, if any.
func bay_at(p: Vector2) -> Bay:
	for y in bays: if y.mid.distance_squared_to(p) < 90.0 and Geometry2D.get_closest_point_to_segment(p, y.a, y.b).distance_to(p) < 1.8: return y
	return null

var _dug := {}
# --- the strongpoints

func _fort_near(p: Vector2) -> float:
	var b := 1e9
	for f in forts: b = minf(b, f.c.distance_to(p))
	return b

## Share of the ground round this place that eyes at this height see: all round near by, further out only towards the enemy.
func _view(p: Vector2, eye: float) -> float:
	var e := Vector3(p.x, eye, p.y); var got := 0.0; var all := 0.0
	for a in 24: for r: float in [18.0, 30.0, 45.0, 60.0, 80.0, 105.0, 135.0, 170.0]:
		var q := p + Vector2.from_angle(a * TAU / 24.0) * r; if absf(q.x) > HALF or (r > 60.0 and q.y > p.y - r * 0.3): continue
		all += 1.0; got += float(land.sees(e, at(q, BUG)))
	return got / all

## Where they stand: the best view within reach of the place each has to hold, on dry, even ground. The line bends to run through them.
func _sites(line: int, count: int) -> void:
	var raw := _raw[line]; var first := forts.size()
	for n in count:
		var mid: float = (n - (count - 1) * 0.5) * HALF * 2.0 / FORTS[-1][1]; var tries: Array[Vector2] = []; var worth := PackedFloat32Array()
		for x in range(-28, 29, 7): for d: float in [-14.0, -7.0, 0.0, 6.0]: var u := clampf(mid + x, -HALF + 36.0, HALF - 36.0); tries.append(Vector2(u, z_at(line, u) + d))
		if line < LINES - 1:             # these look for a place from which they can join in the fight for the front: further forward, and more to the side
			for x in range(-42, 43, 7): for d: float in [-35.0, -28.0, -21.0, -14.0, -7.0]: var p := Vector2(mid + x, z_at(line, mid + x) + d); if near_line(p, line - 1) > 27.0: tries.append(p)
		worth.resize(tries.size())
		var job := WorkerThreadPool.add_group_task(func(k: int) -> void: worth[k] = _site(tries[k], mid, line), tries.size()); WorkerThreadPool.wait_for_group_task_completion(job)
		var b := 0
		for k in tries.size(): if worth[k] > worth[b]: b = k
		var f := Fort.new(); f.line = line; f.c = tries[b]; f.view = _view(f.c, _top(f.c) + 1.1); f.flat = _view(f.c, land.ground(f.c.x, f.c.y) + 0.3); forts.append(f)
	for f in forts.slice(first):
		var top := _top(f.c)
		for j in range(-10, 11): for i in range(-10, 11):
			var q := Vector2(floorf(f.c.x) + i, floorf(f.c.y) + j); var k := int(q.y + 500) * Field.W + int(q.x + 450); var up := smoothstep(9.3, 6.3, q.distance_to(f.c))
			if up > 0.0: land.height[k] = lerpf(land.height[k], top, up); land.mask[k] = maxf(land.mask[k], up * 0.8)
		for c in raw.size(): raw[c].y = lerpf(raw[c].y, f.c.y, smoothstep(48.0, 12.0, absf(raw[c].x - f.c.x)))

func _top(p: Vector2) -> float:
	var sum := 0.0; var most := -1e9
	for a in 12: var q := p + Vector2.from_angle(a * TAU / 12.0) * 6.0; var g := land.ground(q.x, q.y); sum += g; most = maxf(most, g)
	return maxf(sum / 12.0 + MOUND, most + 0.8)

## How much of the fight for the first two trenches a gun up here can take part in: bugs in either, and coming at the front one.
func front_seen(p: Vector2, eye: float) -> float:
	var got := 0; var all := 0; var e := Vector3(p.x, eye, p.y)
	for w: Array in [[0, 0.0, 0.2], [1, 0.0, 0.2], [0, -20.0, BUG]]: for x in range(-120, 121, 8):
		var u := p.x + x; if absf(u) > HALF: continue
		var q := Vector2(u, z_at(w[0], u) + w[1]); all += 1; got += int(q.distance_to(p) < REACH and land.sees(e, at(q, w[2])))
	return float(got) / all

func _site(p: Vector2, mid: float, line: int) -> float:
	var bad := absf(p.x - mid) * 0.005; var g := land.ground(p.x, p.y)
	for r: float in [6.0, RING]: for a in 12:
		var q := p + Vector2.from_angle(a * TAU / 12.0) * r; bad += (0.2 if land.bed_kind[int(q.y + 500) * Field.W + int(q.x + 450)] > 0.05 else 0.0) + 0.006 * maxf(absf(land.ground(q.x, q.y) - g) - 0.8, 0.0)
	var v := _view(p, _top(p) + 1.1)
	return (v if line == LINES - 1 else v * 0.3 + front_seen(p, _top(p) + 1.1) * 0.7) - bad

## The line goes round the southern half; the northern half is a trench of its own.
func _rings() -> void:
	for f in forts:
		var l := lines[f.line]; var a := -1; var b := -1
		for h in l.size(): if l[h].distance_to(f.c) < RING: a = h if a < 0 else a; b = h
		var from := (l[a] - f.c).angle(); if from < 0.0: from += TAU
		var to := (l[b] - f.c).angle(); var out := l.slice(0, a); var n := ceili((from - to) * RING); var m := ceili((TAU + to - from) * RING)
		for h in n + 1: out.append(f.c + Vector2.from_angle(lerpf(from, to, float(h) / n)) * RING)
		for h in m + 1: f.ring.append(f.c + Vector2.from_angle(lerpf(from, TAU + to, float(h) / m)) * RING)
		out.append_array(l.slice(b + 1)); lines[f.line] = out
	for f in forts:
		var l := lines[f.line]; f.west = _index(l, f.ring[0]); f.east = _index(l, f.ring[-1]); f.stair = _index(l, f.c + STAIR * RING)
const STAIR := Vector2(0.5, 0.866)       # between two guns, on the side away from the enemy
func _index(l: PackedVector2Array, q: Vector2) -> int:
	var b := 0
	for h in l.size(): if l[h].distance_squared_to(q) < l[b].distance_squared_to(q): b = h
	return b

func fort_at(p: Vector2) -> Fort:
	for f in forts: if f.c.distance_squared_to(p) < (RING + 1.5) * (RING + 1.5): return f
	return null
## How to get from its line to a place in a strongpoint: [where to leave the line, the way from there, which line]. Empty = not in one, or on the line itself.
func fort_way(p: Vector2) -> Array:
	var f := fort_at(p); if f == null: return []
	if f.c.distance_to(p) < RING - 2.5: return [f.stair, PackedVector2Array([f.c + STAIR * RING, f.c + STAIR * 7.0, f.c + STAIR * 2.0, p]), f.line]
	var n := _index(f.ring, p); if n < 2 or n > f.ring.size() - 3 or lines[f.line][_index(lines[f.line], p)].distance_to(p) < f.ring[n].distance_to(p): return []
	if n < f.ring.size() / 2: return [f.west, f.ring.slice(0, n + 1), f.line]
	var w := f.ring.slice(n); w.reverse(); return [f.east, w, f.line]

## A flat dry place by the road, out of the enemy's sight.
func _flat(mid: float, wide_: float, from: float, to: float, size: float) -> Vector2:
	var best := 1e9; var out := Vector2.ZERO
	for x in range(int(mid - wide_), int(mid + wide_) + 1, 8):
		for d in range(int(from), int(to) + 1, 6):
			var p := Vector2(clampf(x, -HALF + 8.0, HALF - 8.0), 0.0); p.y = z_at(LINES, p.x) + d; var bad := absf(x - mid) * 0.02 + 6.0 * _seen_from_enemy(p)
			for o: Vector2 in [Vector2.ZERO, Vector2(size, 0), Vector2(-size, 0), Vector2(0, size), Vector2(0, -size)]:
				var q := p + o; bad += _steep(q) * 6.0 + (9.0 if land.bed_kind[int(q.y + 500) * Field.W + int(q.x + 450)] > 0.05 or land.in_wood(q.x, q.y) else 0.0)
			for m in dumps + aid: if Vector2(m.x, m.z).distance_to(p) < 20.0: bad += 6.0
			if bad < best: best = bad; out = p
	return out

## Mortars take the ground no gun reaches. They stand where the enemy cannot see them.
func _mortars() -> void:
	var left := PackedFloat32Array(); left.resize(weight.size())
	for k in weight.size(): left[k] = weight[k] if cover[k] == 0 and near_line(cell_pos(k), 0) < -8.0 and near_line(cell_pos(k), 0) > -MARKED else 0.0
	for m in 30:
		var best := 4.0; var bp := Vector2.ZERO
		for k in left.size():
			if left[k] <= 0.0: continue
			var s := 0.0; var i := k % tw; var j := k / tw
			for b in range(maxi(j - 2, 0), mini(j + 3, th)): for a in range(maxi(i - 2, 0), mini(i + 3, tw)): s += left[b * tw + a]
			if s > best: best = s; bp = cell_pos(k)
		if best <= 4.0: break
		marks.append(at(bp))
		for k in left.size(): if cell_pos(k).distance_to(bp) < 19.0: left[k] = 0.0
	_dug.clear()                         # 3 m squares with a trench in or beside them
	for w: PackedVector2Array in lines + links: _mark(w)
	for f in forts: for j in range(-7, 8): for i in range(-7, 8): if Vector2(i, j).length() < 7.5: _dug[Vector2i(((f.c + Vector2(i, j) * 3.0) / 3.0).floor())] = true
	var pits := []
	for x in range(int(20 - HALF), int(HALF) - 19, 12):
		for d: float in [-22.0, -14.0, 14.0, 24.0]:
			var p := Vector2(x, z_at(3, x) + d); pits.append([_seen_from_enemy(p) * 4.0 + _steep(p) * 8.0 + absf(x) * 0.004 + (5.0 if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.05 or land.in_wood(p.x, p.y) else 0.0) + 9.0 * _in_trench(p, 4.5), p])
	pits.sort_custom(func(a, b): return a[0] < b[0])
	for q in pits:
		var ok := mortars.size() < TUBES
		for m in mortars: ok = ok and Vector2(m.x, m.z).distance_to(q[1]) > 40.0
		if ok: mortars.append(at(q[1]))

## Wire runs in front of the front trench. The gaps are left where most guns can hit them.
func _wire() -> void:
	var cols := int(HALF * 2.0 / 4.0); var good := []; var p := PackedVector2Array()
	for c in cols + 1:
		var x := -HALF + c * 4.0; p.append(Vector2(x, z_at(0, x) - 27.0 + 2.0 * sin(x * 0.11)))
		var i := clampi(int((x + HALF) / TG), 0, tw - 1); var j := clampi(int((p[c].y - TOP) / TG), 0, th - 1); var s := 0
		for b in range(-1, 2): for a in range(-1, 2): s += cover[clampi(j + b, 0, th - 1) * tw + clampi(i + a, 0, tw - 1)]
		good.append([s, c])
	good.sort_custom(func(a, b): return a[0] > b[0]); var gaps: Array[int] = []
	for g in good:
		var ok := gaps.size() < maxi(roundi(6 * HALF / 440.0), 2) and absi(g[1] - cols / 2) < cols / 2 - 6
		for o in gaps: ok = ok and absi(o - g[1]) > 24
		if ok: gaps.append(g[1])
	var run := PackedVector2Array()
	for c in cols + 1:
		var open := false
		for g in gaps: open = open or absi(g - c) <= 1
		if open:
			if run.size() > 1: wire.append(run)
			run = PackedVector2Array()
		else: run.append(p[c])
	if run.size() > 1: wire.append(run)
	_belts()
func _belts() -> void:
	for f in forts:                  # a belt round each strongpoint, open where trenches go through
		var run := PackedVector2Array()
		for a in 42:
			var q := f.c + Vector2.from_angle(a * TAU / 41.0) * (RING + BELT); var free := true
			for l: PackedVector2Array in [lines[f.line]] + links: if free and l[0].distance_to(q) < 130.0: for h in range(0, l.size(), 2): if l[h].distance_squared_to(q) < 14.0: free = false; break
			if free: run.append(q)
			if (not free or a == 41):
				if run.size() > 1: wire.append(run)
				run = PackedVector2Array()

## Which side of a trench the spoil goes to, for every point of it: towards the enemy.
func _enemy(_n: int, _h: int) -> Vector2: return Vector2(0, -1)
## The ground falls away there: nothing to heap earth on.
func _drop(_k: int, _y: float) -> bool: return false

func _dig() -> void:
	for q in road:                       # wheels have worn the road bare
		for j in range(-3, 5): for i in range(-3, 5): var c := Vector2(floorf(q.x) + i, floorf(q.y) + j); var k := int(c.y + 500) * Field.W + clampi(int(c.x + 450), 0, Field.W - 1); land.mask[k] = minf(land.mask[k], -0.5 * smoothstep(3.4, 1.2, c.distance_to(q)))
	var W := Field.W; var d := PackedFloat32Array(); d.resize(W * Land.DEEP); d.fill(99.0); var base := PackedFloat32Array(); base.resize(W * Land.DEEP); var bed := PackedByteArray(); bed.resize(W * Land.DEEP); var rise := PackedFloat32Array(); rise.resize(W * Land.DEEP); var low := PackedFloat32Array(); low.resize(W * Land.DEEP)
	dug = lines + links; var many := lines.size(); var broad := PackedFloat32Array(); broad.resize(many); for w in wide: broad.append(0.8 if w else 0.0)
	for y in bays: dug.append(y.path); broad.append(0.0); dug.append(_bar(y)); broad.append(1.0)
	for f in forts: dug.append(f.ring); broad.append(0.0)
	for n in dug.size():         # the spoil of a line goes on the enemy's side only: a bank behind it would shelter whoever takes it
		var l := dug[n]; var bottom := PackedFloat32Array()      # its floor is cut down wherever the ground is too steep to walk
		for p in l: bottom.append(land.ground(p.x, p.y) - (1.35 if _deep(p) else 0.0))
		for k in range(1, l.size()): bottom[k] = minf(bottom[k], bottom[k - 1] + 0.45 * l[k].distance_to(l[k - 1]))
		for k in range(l.size() - 2, -1, -1): bottom[k] = minf(bottom[k], bottom[k + 1] + 0.45 * l[k].distance_to(l[k + 1]))
		if n >= many and n < many + links.size() and link_from[n - many] == 4: for k in 10: var h := l.size() - 1 - k; bottom[h] = lerpf(land.ground(l[h].x, l[h].y), bottom[h], k / 10.0)      # a ramp up to the road
		for h in l.size():
			var p := l[h]; var y := land.ground(p.x, p.y); var wet := not _deep(p)
			if wet and n < many: dams.append(p)
			var i0 := int(p.x + 450.0); var j0 := int(p.y + 500.0); var to := _enemy(n, h)
			for j in range(j0 - 6, j0 + 8):
				for i in range(i0 - 6, i0 + 8):
					var e := maxf(Vector2(i - 450.0, j - 500.0).distance_to(p) - broad[n], 0.0); var k := j * W + i
					if e < d[k] and not _drop(k, y): d[k] = e; base[k] = y; low[k] = bottom[h]; bed[k] = int(wet); rise[k] = 0.0 if n >= many and h > l.size() - 5 and n < many + links.size() and link_from[n - many] == 4 else 0.3 if n >= many else 0.6 if (i - 450.0 - p.x) * to.x + (j - 500.0 - p.y) * to.y > 0.0 else 0.0
	for k in W * Land.DEEP:
		if d[k] > 5.0: continue
		if bed[k]:                 # a chest-high bank across the bed, men behind it
			if d[k] < 1.75: land.height[k] = minf(land.height[k], lerpf(low[k], base[k], smoothstep(1.0, 1.75, d[k])))
			if rise[k] > 0.5: var f := smoothstep(0.9, 1.7, d[k]) * smoothstep(4.6, 3.0, d[k]); land.height[k] = maxf(land.height[k], base[k] + 1.3 * f); land.mask[k] = maxf(land.mask[k], f)
		elif d[k] < 1.7: land.height[k] = minf(land.height[k], lerpf(low[k], base[k], smoothstep(1.0, 1.75, d[k]))); land.mask[k] = -0.75
		elif rise[k] > 0.0: land.height[k] = maxf(land.height[k], lerpf(land.height[k], base[k] + rise[k], smoothstep(4.6, 2.6, d[k]))); land.mask[k] = maxf(land.mask[k], smoothstep(4.8, 2.8, d[k]) * 0.9)
	for m in mortars + artillery:
		for j in range(-6, 7): for i in range(-6, 7):
			var e := Vector2(i, j).length(); var k := (int(m.z + 500) + j) * W + int(m.x + 450) + i
			if e < 6.0: land.height[k] += -1.2 * smoothstep(3.6, 2.6, e) + 0.6 * smoothstep(1.4, 0.0, absf(e - 4.4)); land.mask[k] = maxf(land.mask[k], 0.8 * smoothstep(5.8, 4.6, e))

func _people() -> void:
	for i in LINES:
		var l := lines[i]; var step: int = [3, 6, 8, 12, 16][i]
		for k in range(2, l.size(), step):
			var free := true
			for g in guns: free = free and Vector2(g.pos.x, g.pos.z).distance_to(l[k]) > 2.6
			if free: men.append(at(l[k], 0.75 if _deep(l[k]) else 0.0))
	for y in bays:                # squads held back rest in the side trenches
		if y.kind == "rest": var t := (y.b - y.a).normalized(); for a in 10: reserve.append(at(y.mid + t * (a % 5 - 2) * 2.6 + y.out * (a / 5 * 1.6 - 0.8))); reserve_line.append(y.line)

## Share of the ground that matters, covered by at least n guns; and of the front trench, by guns behind it.
func share(n: int) -> float:
	var a := 0.0; var b := 0.0
	for k in weight.size(): if near_line(cell_pos(k), 0) < -6.0: b += weight[k]; a += weight[k] if cover[k] >= n else 0.0
	return a / b
func front_held() -> float:
	var hit := 0; var n := 0
	for x in range(int(10 - HALF), int(HALF) - 9, 5):
		n += 1; var q := _floor(x) + Vector3(0, 1.5, 0)      # the back of a bug standing in it
		for g in guns:
			if g.line != 1: continue
			var v := q - g.pos
			if Vector2(v.x, v.z).length() < REACH and absf(atan2(v.x, -v.z) - g.yaw) < ARC and land.sees(g.pos, q): hit += 1; break
	return float(hit) / n

func _deep(p: Vector2) -> bool: return land.bed_kind[int(p.y + 500.5) * Field.W + int(p.x + 450.5)] <= 0.3
## The dug bottom of the front trench nearest x.
func _floor(x: float) -> Vector3:
	var b := lines[0][0]
	for p in lines[0]: if absf(p.x - x) < absf(b.x - x): b = p
	return at(b)

## What the guns really hit, looked at again once the earth has been moved.
func _measure() -> void:
	cover.fill(0)
	for g in guns:
		var seen := PackedInt32Array()
		for k in g.sees: if land.sees(g.pos, at(cell_pos(k), BUG)): seen.append(k); cover[k] += 1
		g.sees = seen

# --- what the men ask. Here: five lines from one edge to the other, cut into sectors. Another place answers in its own way: Siting

const NEED := [22, 20, 18, 16, 28]           # men a sector wants on each line while that line is the one that holds; the last: a strongpoint, for the sectors it stands between
const START := [20, 20, 10, 2, 20]           # men it has there at the start, in squads of ten; the fourth line is kept nearly empty, to fall back into

func sec_of(x: float) -> int: return clampi(int((x + HALF) / (HALF * 2.0) * SECS), 0, SECS - 1)
func in_x(x: float) -> float: return clampf(x, 1.0 - HALF, HALF - 1.0)
func _parts() -> void:
	stretches_wide = SECS; var w := HALF * 2.0 / SECS; var last := LINES - 1
	for l in LINES: for k in SECS:
		var e := Stretch.new(); e.stage = l; e.sec = k; e.need = NEED[l]; e.start = START[l]; e.spare = l == last - 1; var x := -HALF + (k + 0.5) * w; e.mid = Vector2(x, z_at(l, x)); stretches.append(e)
		for o: int in [k - 1, k + 1]: if o >= 0 and o < SECS: e.side.append(l * SECS + o)
		if l < last: e.back.append((l + 1) * SECS + k)
		if l > 0: e.ahead.append((l - 1) * SECS + k)
		for a in range(l + 1, LINES): for o: int in [k, k - 1, k + 1]: if o >= 0 and o < SECS: e.after.append(a * SECS + o)
		if l == last:                # at a strongpoint: all round it, wire and all
			e.fort = k * FORTS[-1][1] / SECS * 2; for o in SECS: if o * FORTS[-1][1] / SECS * 2 == e.fort: e.same.append(l * SECS + o)
			_round(forts[e.fort].c, e.cells); continue
		x = -HALF + k * w
		while x < -HALF + (k + 1) * w:
			for o: float in [-6.0, 2.0]: var c := cell(Vector2(x, z_at(l, x) + o)); if c not in e.cells: e.cells.append(c)
			x += 4.0
	for f in forts:
		f.kept = f.line == last
		if f.kept: for k in SECS: if stretches[last * SECS + k].fort == forts.find(f): f.near.append(last * SECS + k)
		if not f.kept: for o: float in [-12.0, 12.0]: f.near.append(f.line * SECS + sec_of(f.c.x + o))
	for g in guns: g.s = g.line * SECS + sec_of(g.pos.x)
	for n in reserve.size(): reserve_at.append(reserve_line[n] * SECS + sec_of(reserve[n].x))
	for d in WARD:
		var y := Ward.new(); y.fwd = d + BATTERIES; y.rear = d * BATTERIES / WARD; y.home = 2 * SECS + sec_of(dumps[y.fwd].x); wards.append(y)
		for l in 3: for o: float in [5.0, 105.0]: var k := l * SECS + sec_of(d * 110.0 + o - HALF); if l == 2 and k not in y.guards: y.guards.append(k)
func cell(p: Vector2) -> int: return int((p.y + 500.0) / 8.0) * Horde.CW + int((p.x + 450.0) / 8.0)
func _round(p: Vector2, out: PackedInt32Array) -> void: for b in range(-3, 4): for a in range(-3, 4): var q := p + Vector2(a, b) * 8.0; if q.distance_to(p) < 23.0: out.append(cell(q))

## Where men stand on the stretches: [stretch, place, gun or -1], guns first, then a man every 3 m or so between them.
func steps() -> Array:
	var out := []
	for i in LINES - 1:
		var l := lines[i]; var spots := []
		for g in guns.size(): if guns[g].line == i and guns[g].fort < 0: var q := Vector2(guns[g].pos.x, guns[g].pos.z); spots.append([l[nearest(i, q)], g, q])
		for h in range(2, l.size() - 2, 3):
			var free := fort_at(l[h]) == null
			for e: Array in spots: free = free and (e[1] < 0 or l[h].distance_to(e[2]) > 2.4)
			if free: spots.append([l[h], -1])
		for e: Array in spots: out.append([i * SECS + sec_of(e[0].x), e[0], e[1]])
	return out
func fort_steps(n: int) -> PackedVector2Array:
	var f := forts[n]; var out := PackedVector2Array(); var l := lines[f.line]
	for h in range(1, f.ring.size() - 1, 2): out.append(f.ring[h])
	for h in range(f.west + 1, f.east, 2): out.append(l[h])
	return out

func nearest(i: int, q: Vector2) -> int:
	var b := 0; var bd := 1e9; var ln := ways[i]
	var c := int((q.x + HALF) / (HALF * 2.0) * ln.size())      # a line runs steadily from left to right: only look near where it should be
	for h in range(clampi(c - 90, 0, ln.size() - 1), clampi(c + 90, 1, ln.size())): var d := ln[h].distance_squared_to(q); if d < bd: bd = d; b = h
	return b

var _join: Array = []                        # per link: from line, point on it, point on the next, wide
func _part(l: PackedVector2Array, a: int, b: int) -> PackedVector2Array:
	var out := l.slice(mini(a, b), maxi(a, b) + 1); if b < a: out.reverse()
	return out
func _along(men_: Garrison, la: int, a: int, lb: int, b: int) -> PackedVector2Array:
	if _join.is_empty(): for n in links.size(): var i := link_from[n]; _join.append([i, nearest(i, links[n][0]), nearest(i + 1, links[n][-1]), wide[n]])
	if la == lb: return _part(ways[la], a, b)
	var fwd := lb > la; var from := la if fwd else la - 1; var best := 1e9; var bn := -1
	for n in _join.size():
		if _join[n][0] != from: continue
		var ja: int = _join[n][1 if fwd else 2]; var jb: int = _join[n][2 if fwd else 1]
		var c := absf(a - ja) + links[n].size() + absf(b - jb) * (1.0 if absi(lb - la) == 1 else 0.5)
		if not _join[n][3]: c += 20.0        # the wide ones are easier going
		if men_.held[sec_of(ways[la][ja].x)] > la and not fwd: c += 60.0
		if c < best: best = c; bn = n
	var ja: int = _join[bn][1 if fwd else 2]; var jb: int = _join[bn][2 if fwd else 1]
	var out := _part(ways[la], a, ja); var k := links[bn].duplicate(); if not fwd: k.reverse()
	out.append_array(k); out.append_array(_along(men_, la + 1 if fwd else la - 1, jb, lb, b)); return out

## The way through the trenches from here to there. A place behind the lines is reached from the trench just in front of it.
func route(men_: Garrison, here: Vector2, end: Vector2) -> PackedVector2Array:
	var line := 0; var idx := 0; var bd := 1e9; var la := 0; var a := 0; var ad := 1e9; var out := PackedVector2Array()
	for l in ways.size():
		var h := nearest(l, here); var d := ways[l][h].distance_to(here); if d < ad: ad = d; la = l; a = h
		h = nearest(l, end); d = ways[l][h].distance_to(end); if d < bd: bd = d; line = l; idx = h
	if bd > 3.0: line = maxi(before_line(end), 0); idx = nearest(line, end)
	var from := bay_at(here); var into := bay_at(end)
	if from and from == into: out.append(end); return out
	if from: out = from.path.duplicate(); out.reverse(); la = from.line; a = from.idx      # out through the passage
	var up := fort_way(here) if from == null else []; var in_ := fort_way(end) if into == null else []      # the same for a strongpoint
	if up.size(): out = up[1].duplicate(); out.reverse(); la = up[2]; a = up[0]
	if in_.size(): line = in_[2]; idx = in_[0]
	if into: line = into.line; idx = into.idx
	out.append_array(_along(men_, la, a, line, idx)); if into: out.append_array(into.path)
	if in_.size(): out.append_array(in_[1])
	out.append(end); return out
## The last line (or road) in front of this place, -1 = none.
func before_line(q: Vector2) -> int:
	var l := LINES
	while l >= 0 and z_at(l, in_x(q.x)) > q.y: l -= 1
	return l
func before(q: Vector2) -> int: var l := mini(before_line(q), LINES - 1); return l * SECS + sec_of(q.x) if l >= 0 else -1

func apart(a: Vector2, b: Vector2) -> float: return absf(a.x - b.x)
## As near to this place as one can stand on a stretch, no further than so much from its middle.
func along(k: int, q: Vector2, far: float) -> Vector2: var x := clampf(q.x, stretches[k].mid.x - far, stretches[k].mid.x + far); return Vector2(x, z_at(stretches[k].stage, x))
func stretch_at(q: Vector2) -> int:
	var b := 0; for l in LINES: if absf(z_at(l, q.x) - q.y) < absf(z_at(b, q.x) - q.y): b = l
	return b * SECS + sec_of(q.x)
## The stretch that holds where this man is.
func fight_at(men_: Garrison, q: Vector2) -> int: var k := sec_of(q.x); return mini(men_.held[k], LINES - 1) * SECS + k
func _hold_z(men_: Garrison, x: float) -> float: return z_at(mini(men_.held[sec_of(x)], LINES - 1), in_x(x))
func behind_fight(men_: Garrison, q: Vector2) -> bool: return q.y > _hold_z(men_, q.x) + 6.0
func ward_of(q: Vector2) -> int: return clampi(int((q.x + HALF) / 110.0), 0, WARD - 1)
func border(k: int, o: int) -> Vector2: var e := stretches[k]; return lines[e.stage][nearest(e.stage, Vector2(-HALF + maxi(e.sec, stretches[o].sec) * HALF * 2.0 / SECS, e.mid.y))]
func bay_no(k: int, q: Vector2) -> int: return stretches[k].stage * 113 + clampi(int((q.x + 450.0) / 8.0), 0, 112)

## Those who run: to somewhere two lines further back, over open ground and round the strongpoints.
func rally(men_: Garrison, c: Vector2, s: int) -> Vector2:
	var l := maxi(stretches[s].stage, mini(men_.held[sec_of(c.x)], LINES - 1)) + 2; var x := clampf(c.x + men_.rng.randf_range(-15, 15), 15.0 - HALF, HALF - 15.0)
	return Vector2(x, z_at(l, x) + 9.0) if l < LINES else Vector2(x, z_at(LINES - 1, x) + 45.0)
func flee(men_: Garrison, a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([a.lerp(b, 0.35) + Vector2(men_.rng.randf_range(-7, 7), 0)])
	for f in forts:
		var q := Geometry2D.get_closest_point_to_segment(f.c, a, b); if q.distance_to(f.c) < 21.0 and a.distance_to(f.c) > 21.0: out = PackedVector2Array([Vector2(f.c.x + (24.0 if q.x > f.c.x else -24.0), f.c.y)])
	out.append(b); return out
## They cannot stay there: the enemy is close, or it lies before the trench that holds.
func no_rest(men_: Garrison, q: Vector2, close: bool) -> bool: return (close or q.y < _hold_z(men_, q.x)) and q.y < z_at(LINES - 1, in_x(q.x)) + 40.0

## New men come up the road from far behind; some are on it when it starts.
func arrive(x: float, _n: int, g: int) -> Vector3: return at(Vector2(lerpf(-300, 300, x) + g % 2 * 1.4, 905.0 + g / 2 * 2.0))
func on_road(n: int) -> Vector3: return at(Vector2(camp[n].x + n % 2 * 1.4, 330.0 + n / 20 * 95.0 + n % 10 / 2 * 2.0))
func march(from: Vector3, n: int) -> PackedVector2Array: return PackedVector2Array([Vector2(from.x, camp[n].z + 40.0), Vector2(camp[n].x, camp[n].z)])

# for the mortars and field guns
## No shells on a trench our men are in, or are on their way to.
func safe(men_: Garrison, q: Vector2) -> bool:
	var k := sec_of(q.x); var h := men_.held[k]; if h > 0 and men_.push[(h - 1) * SECS + k] >= 0.0: h -= 1
	for n in forts.size(): if men_.gone[n] == 0 and q.distance_to(forts[n].c) < 28.0: return false
	return q.y < z_at(mini(h, LINES - 1), in_x(q.x)) - (14.0 if h < LINES - 1 else 32.0)
## Some place before the trench that holds, for a gun standing there: no further to the side than that, between so far and so far out.
func out_there(men_: Garrison, r: RandomNumberGenerator, from: Vector3, side: float, near: float, far: float) -> Vector2:
	var x := clampf(from.x + r.randf_range(-side, side), 8.0 - HALF, HALF - 8.0); var k := men_.held[sec_of(x)]; return Vector2(x, (z_at(k, x) if k < LINES else z_at(LINES - 1, x) + 60.0) - r.randf_range(near, far))

## See col in the shader: how far each part of the front has been taken.
func columns(men_: Garrison, hz: Horde) -> void:
	for c in 113:
		var x := c * 8.0 - 450.0; var h := men_.held[sec_of(x)]; var z := []; if absf(x) > HALF + 10.0: hz.cols[c * 2] = Vector4.ONE * 5000.0; hz.cols[c * 2 + 1] = Vector4.ONE * 5000.0; continue      # nobody has dug there
		for l in LINES: z.append(z_at(l, x))
		hz.cols[c * 2] = Vector4(z[0], z[1], z[2], z[3]); hz.cols[c * 2 + 1] = Vector4(z[4], z[h] if h < LINES else z[LINES - 1] + 60.0, 0, 0)

func fill() -> void: pass                    # what the swarm has to know of the ground: Siting
# names, for the reports
func where(k: int) -> String: return "Sector %d" % (stretches[k].sec + 1)
func trench(k: int) -> String: var e := stretches[k]; return "strongpoint %d" % (e.fort + 1) if e.fort >= 0 else ["front", "second", "third", "fourth"][e.stage] + " line"
func near_name(p: Vector3) -> String: return "Sector %d" % (sec_of(p.x) + 1)
