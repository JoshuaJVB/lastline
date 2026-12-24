class_name Defence extends RefCounted
## The Guard looks at the land and works out its own defence. It is told nothing about rivers or woods, only what can be seen from where.
## All numbers are ours: first guesses, sized after the closer spaced real trench systems (lines 50-100 m apart).

const HALF := 440.0          # m either side of the middle: the lines run off both edges of the land, there is a neighbour there
const COL := 10.0            # one decision every 10 m along the front
const EYE := 1.0             # a man on the firing step, above the ground before digging
const BUG := 1.0
const REACH := 110.0         # heavy stubber
const ARC := 0.6             # rad either side
const FRONT_GUNS := 13
const REAR_GUNS := 9
const TG := 6.0              # grid of ground to be covered

class Gun:
	var pos: Vector3
	var yaw: float           # 0 = straight at the enemy
	var rear: bool
	var sees := PackedInt32Array()
class Spot:                  # a place a gun could stand
	var pos: Vector3
	var rear: bool
	var cells := PackedInt32Array()
	var yaws := PackedFloat32Array()

var land: Land
var lines: Array[PackedVector2Array] = []    # front, second, last: dug path, a point a metre
var links: Array[PackedVector2Array] = []
var link_from: Array[int] = []               # line it starts at
var dug: Array[PackedVector2Array] = []
var guns: Array[Gun] = []
var mortars: Array[Vector3] = []
var marks: Array[Vector3] = []               # ground the mortars are laid on: no gun sees it
var men: Array[Vector3] = []
var reserve: Array[Vector3] = []
var wire: Array[PackedVector2Array] = []
var dams: Array[Vector2] = []                # where a line crosses a bed: a bank instead of a trench
var stumps: Array[Vector3] = []
var tw := 0
var th := 0
var weight := PackedFloat32Array()           # how much a cell matters
var cover := PackedInt32Array()              # guns that can hit it
var _raw: Array[PackedVector2Array] = []

func at(p: Vector2, up := 0.0) -> Vector3: return Vector3(clampf(p.x, -447, 447), land.ground(p.x, p.y) + up, p.y)
func cell_pos(k: int) -> Vector2: return Vector2(-HALF + (k % tw + 0.5) * TG, -130.0 + (k / tw + 0.5) * TG)

func plan(l: Land) -> void:
	land = l
	_line(0, func(x: float) -> Vector2: return Vector2(-66, 48), _front_cost, 9.0)
	var grown := land.wood.duplicate(); _fell(func(d: float, _p: Vector2) -> bool: return d > -38.0 and d < 95.0, grown)
	_line(1, func(x: float) -> Vector2: var z := z_at(0, x); return Vector2(z + 42, z + 88), _second_cost, 7.0)
	land.wood = grown.duplicate(); _fell(func(d: float, p: Vector2) -> bool: return d > -38.0 and near_line(p, 1) < 8.0, grown)
	_line(2, func(x: float) -> Vector2: var z := z_at(1, x); return Vector2(z + 44, z + 84), _last_cost, 5.0)
	_links(0); _links(1)
	for i in 3: lines.append(_bays(_raw[i], [1.6, 1.2, 0.8][i], [9.0, 12.0, 16.0][i]))
	_stumps(); _guns(); _mortars(); _wire(); _dig(); _measure(); _people()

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
	var e := at(p, EYE); var got := 0.0; var all := 0.0
	for r: float in [15.0, 30.0, 45.0, 60.0, 80.0, 100.0]:
		for a in range(-3, 4):
			var q := p + Vector2(sin(a * 0.3), -cos(a * 0.3)) * r; var w := 1.6 - r * 0.01; all += w
			if land.sees(e, at(q, BUG)): got += w
	return 10.0 * (1.0 - got / all) + 8.0 * _steep(p) + (3.0 if land.in_wood(p.x, p.y) else 0.0)

func _seen_from_enemy(p: Vector2) -> float:
	var n := 0; var z := z_at(0, clampf(p.x, -HALF, HALF))
	for a in range(-2, 3): for d: float in [45.0, 95.0]: n += int(land.sees(at(Vector2(p.x + a * 28.0, z - d), 1.6), at(p, 1.0)))
	return n / 10.0

## The second line must be able to shoot into the front trench once it is lost, and be seen by the enemy as little as that allows.
func _second_cost(p: Vector2) -> float:
	var e := at(p, EYE); var hit := 0
	for a in range(-4, 5): var x := clampf(p.x + a * 9.0, -HALF, HALF); hit += int(land.sees(e, at(Vector2(x, z_at(0, x)), 0.2)))
	return 9.0 * (1.0 - hit / 9.0) + 4.0 * _seen_from_enemy(p) + 6.0 * _steep(p)

func _last_cost(p: Vector2) -> float:
	var e := at(p, EYE); var hit := 0
	for a in range(-2, 3): var x := clampf(p.x + a * 14.0, -HALF, HALF); hit += int(land.sees(e, at(Vector2(x, z_at(1, x)), 0.2)))
	return 4.0 * (1.0 - hit / 5.0) + 8.0 * _seen_from_enemy(p) + 6.0 * _steep(p)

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
		found.append([sum, path]); x += 10.0
	found.sort_custom(func(p, q): return p[0] < q[0]); var taken: Array[float] = []
	for f in found:
		var mid: float = f[1][4].x; var ok := true
		for t in taken: ok = ok and absf(t - mid) > 62.0
		if ok and taken.size() < 13: taken.append(mid); links.append(_bays(f[1], 2.4, 7.0)); link_from.append(i)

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

## The Guard needs timber and a view: it fells the woods close in front of the front trench and everything between there and the second line.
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
	tw = int(HALF * 2.0 / TG); th = int(230.0 / TG); weight.resize(tw * th); cover.resize(tw * th)
	var eyes: Array[Vector3] = []
	for x in range(-430, 431, 20): eyes.append(at(Vector2(x, z_at(0, x)), EYE))
	for k in tw * th:
		var p := cell_pos(k); var d := near_line(p, 0)
		if d < -105.0 or near_line(p, 1) > -4.0: continue
		var n := 0; var got := 0
		for e in eyes: if absf(e.x - p.x) < 70.0: n += 1; got += int(land.sees(e, at(p, BUG)))
		weight[k] = (1.0 + 3.0 * (1.0 - float(got) / maxf(n, 1))) * (1.0 + 0.6 * smoothstep(-70.0, -10.0, d))
	var spots: Array[Spot] = []
	for i in 2:
		for x in range(-432, 433, 8):
			var s := Spot.new(); var p := Vector2(x, z_at(i, x)); s.pos = at(p, EYE + 0.1); s.rear = i == 1
			if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.3: continue
			for k in tw * th:
				if weight[k] <= 0.0: continue
				var q := cell_pos(k); var v := q - p; var l := v.length()
				if l > REACH or l < 5.0 or (i == 0 and v.y > 2.0): continue
				var a := atan2(v.x, -v.y)
				if absf(a) < 1.6 and land.sees(s.pos, at(q, BUG)): s.cells.append(k); s.yaws.append(a)
			spots.append(s)
	for g in FRONT_GUNS + REAR_GUNS:
		var rear := g >= FRONT_GUNS; var best := 0.0; var bs: Spot; var by := 0.0
		for s in spots:
			if s.rear != rear: continue
			var crowd := 1.0
			for o in guns: if o.rear == rear: crowd *= smoothstep(12.0, 45.0, o.pos.distance_to(s.pos))
			if crowd <= 0.0: continue
			for y: float in [-0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 0.9]:
				var v := 0.0
				for c in s.cells.size():
					if absf(s.yaws[c] - y) > ARC: continue
					var k := s.cells[c]; var w: float = weight[k] * [1.0, 0.45, 0.15, 0.05][mini(cover[k], 3)]
					if rear: w *= 5.0 if near_line(cell_pos(k), 0) > -7.0 else 0.4
					v += w
				if v * crowd > best: best = v * crowd; bs = s; by = y
		if bs == null: break
		var gun := Gun.new(); gun.pos = bs.pos; gun.yaw = by; gun.rear = rear
		for c in bs.cells.size(): if absf(bs.yaws[c] - by) <= ARC: gun.sees.append(bs.cells[c]); cover[bs.cells[c]] += 1
		guns.append(gun)

## Mortars take the ground no gun reaches. They stand where the enemy cannot see them.
func _mortars() -> void:
	var left := PackedFloat32Array(); left.resize(weight.size())
	for k in weight.size(): left[k] = weight[k] if cover[k] == 0 and near_line(cell_pos(k), 0) < -8.0 else 0.0
	for m in 16:
		var best := 4.0; var bp := Vector2.ZERO
		for k in left.size():
			if left[k] <= 0.0: continue
			var s := 0.0; var i := k % tw; var j := k / tw
			for b in range(maxi(j - 2, 0), mini(j + 3, th)): for a in range(maxi(i - 2, 0), mini(i + 3, tw)): s += left[b * tw + a]
			if s > best: best = s; bp = cell_pos(k)
		if best <= 4.0: break
		marks.append(at(bp))
		for k in left.size(): if cell_pos(k).distance_to(bp) < 19.0: left[k] = 0.0
	var pits := []
	for x in range(-420, 421, 12):
		for d: float in [-22.0, -14.0, 14.0, 24.0]:
			var p := Vector2(x, z_at(2, x) + d); pits.append([_seen_from_enemy(p) * 4.0 + _steep(p) * 8.0 + absf(x) * 0.004 + (5.0 if land.bed_kind[int(p.y + 500) * Field.W + int(p.x + 450)] > 0.05 or land.in_wood(p.x, p.y) else 0.0), p])
	pits.sort_custom(func(a, b): return a[0] < b[0])
	for q in pits:
		var ok := mortars.size() < 8
		for m in mortars: ok = ok and Vector2(m.x, m.z).distance_to(q[1]) > 40.0
		if ok: mortars.append(at(q[1]))

## Wire runs in front of the front trench. The gaps are left where most guns can hit them.
func _wire() -> void:
	var cols := int(HALF * 2.0 / 4.0); var good := []; var p := PackedVector2Array()
	for c in cols + 1:
		var x := -HALF + c * 4.0; p.append(Vector2(x, z_at(0, x) - 27.0 + 2.0 * sin(x * 0.11)))
		var i := clampi(int((x + HALF) / TG), 0, tw - 1); var j := clampi(int((p[c].y + 130.0) / TG), 0, th - 1); var s := 0
		for b in range(-1, 2): for a in range(-1, 2): s += cover[clampi(j + b, 0, th - 1) * tw + clampi(i + a, 0, tw - 1)]
		good.append([s, c])
	good.sort_custom(func(a, b): return a[0] > b[0]); var gaps: Array[int] = []
	for g in good:
		var ok := gaps.size() < 6 and absi(g[1] - cols / 2) < cols / 2 - 6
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

func _dig() -> void:
	var W := Field.W; var d := PackedFloat32Array(); d.resize(W * Field.H); d.fill(99.0); var base := PackedFloat32Array(); base.resize(W * Field.H); var bed := PackedByteArray(); bed.resize(W * Field.H); var rise := PackedFloat32Array(); rise.resize(W * Field.H); var low := PackedFloat32Array(); low.resize(W * Field.H)
	dug = lines + links
	for n in dug.size():         # the spoil of a line goes on the enemy's side only: a bank behind it would shelter whoever takes it
		var l := dug[n]; var bottom := PackedFloat32Array()      # its floor is cut down wherever the ground is too steep to walk
		for p in l: bottom.append(land.ground(p.x, p.y) - (1.35 if _deep(p) else 0.0))
		for k in range(1, l.size()): bottom[k] = minf(bottom[k], bottom[k - 1] + 0.45 * l[k].distance_to(l[k - 1]))
		for k in range(l.size() - 2, -1, -1): bottom[k] = minf(bottom[k], bottom[k + 1] + 0.45 * l[k].distance_to(l[k + 1]))
		for h in l.size():
			var p := l[h]; var y := land.ground(p.x, p.y); var wet := not _deep(p)
			if wet and n < 3: dams.append(p)
			var i0 := int(p.x + 450.0); var j0 := int(p.y + 500.0)
			for j in range(j0 - 5, j0 + 7):
				for i in range(i0 - 5, i0 + 7):
					var e := Vector2(i - 450.0, j - 500.0).distance_to(p); var k := j * W + i
					if e < d[k]: d[k] = e; base[k] = y; low[k] = bottom[h]; bed[k] = int(wet); rise[k] = 0.3 if n >= 3 else 0.6 if j - 500.0 < p.y else 0.0
	for k in W * Field.H:
		if d[k] > 5.0: continue
		if bed[k]:                 # a chest-high bank across the bed, men behind it
			if d[k] < 1.75: land.height[k] = minf(land.height[k], lerpf(low[k], base[k], smoothstep(1.0, 1.75, d[k])))
			if rise[k] > 0.5: var f := smoothstep(0.9, 1.7, d[k]) * smoothstep(4.6, 3.0, d[k]); land.height[k] = maxf(land.height[k], base[k] + 1.3 * f); land.mask[k] = maxf(land.mask[k], f)
		elif d[k] < 1.7: land.height[k] = minf(land.height[k], lerpf(low[k], base[k], smoothstep(1.0, 1.75, d[k]))); land.mask[k] = -0.75
		elif rise[k] > 0.0: land.height[k] = maxf(land.height[k], lerpf(land.height[k], base[k] + rise[k], smoothstep(4.6, 2.6, d[k]))); land.mask[k] = maxf(land.mask[k], smoothstep(4.8, 2.8, d[k]) * 0.9)
	for m in mortars:
		for j in range(-6, 7): for i in range(-6, 7):
			var e := Vector2(i, j).length(); var k := (int(m.z + 500) + j) * W + int(m.x + 450) + i
			if e < 6.0: land.height[k] += -1.2 * smoothstep(3.6, 2.6, e) + 0.6 * smoothstep(1.4, 0.0, absf(e - 4.4)); land.mask[k] = maxf(land.mask[k], 0.8 * smoothstep(5.8, 4.6, e))

func _people() -> void:
	for i in 3:
		var l := lines[i]; var step: int = [3, 8, 16][i]
		for k in range(2, l.size(), step):
			var free := true
			for g in guns: free = free and Vector2(g.pos.x, g.pos.z).distance_to(l[k]) > 2.6
			if free: men.append(at(l[k], 0.75 if _deep(l[k]) else 0.0))
	for k in range(-5, 6):        # squads held back in the last trench, near the ways forward
		var x := clampf(k * 80.0, -HALF + 8, HALF - 8)
		for a in 10: reserve.append(at(Vector2(x + a % 5 * 1.6 - 3.2, z_at(2, x) + 6.0 + a / 5 * 1.7)))

## Share of the ground that matters, covered by at least n guns; and of the front trench, by guns behind it.
func share(n: int) -> float:
	var a := 0.0; var b := 0.0
	for k in weight.size(): if near_line(cell_pos(k), 0) < -6.0: b += weight[k]; a += weight[k] if cover[k] >= n else 0.0
	return a / b
func front_held() -> float:
	var hit := 0; var n := 0
	for x in range(-430, 431, 5):
		n += 1; var q := _floor(x) + Vector3(0, 1.5, 0)      # the back of a bug standing in it
		for g in guns:
			if not g.rear: continue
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
