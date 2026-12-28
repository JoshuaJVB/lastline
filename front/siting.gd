class_name Siting extends Defence
## A defence on any ground: a net of trenches of whatever shape, worked out from the land by tools/siting.py and read here. Several positions can stand side by side,
## each a net of its own. Here it is dug, and here the men's questions are answered: which way through the trenches, what lies behind which, who has the enemy before him.
## Numbers are ours, as in Defence.

const NAMES := {"breach": "The breach", "spur": "The spur", "canyon": "The canyon"}
const THIN := 0.75           # of the men a trench wants, so many stand in it from the start; in those further back fewer
const THIN_BACK := 0.6
var file := ""
var only := ""               # tests: this position alone
var places: Array[String] = []
var tracks: Array[PackedVector2Array] = []     # per position, from its trenches to the edge of the land
var home := PackedInt32Array()                 # the camp's places: which position
var _of_line: Array[PackedInt32Array] = []     # per point of a line: its stretch
var _to: Array[PackedVector2Array] = []        # per point of a line: where the enemy is
var _net := AStar2D.new()
var _inner := PackedInt32Array()               # per strongpoint: the point inside from which every gun can be reached
var _first := PackedInt32Array()               # per stretch: its first piece in the list of places that fire is counted on
var _base := PackedFloat32Array()

func plan(l: Land) -> void:
	land = l; stretches_wide = 0; SECS = 1; var all: Array = JSON.parse_string(FileAccess.get_file_as_string(file)); if only != "": all = all.filter(func(q: Dictionary) -> bool: return q.name in only.split(","))
	BATTERIES = all.size(); TUBES = 0; WARD = 0; GUNS = []; FORTS = []
	for q: Dictionary in all: dumps.append(at(_v(q.rear.dump))); aid.append(at(_v(q.rear.aid)))
	for q: Dictionary in all: _take(q)
	_mounds(); _circles(); _trees()
	for m in mortars.size(): mortars[m] = at(Vector2(mortars[m].x, mortars[m].z))
	_belts(); _dug.clear(); _dig(); _refit(); _people(); _wards(); _weave()

func _v(a: Array) -> Vector2: return Vector2(a[0], a[1])
func _vs(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array(); for q: Array in a: o.append(_v(q))
	return o
func _ints(a: Array, more: int) -> Array[int]:
	var o: Array[int] = []; for q: float in a: o.append(int(q) + more)
	return o

func _take(q: Dictionary) -> void:
	var place := places.size(); places.append(q.name); var s0 := stretches.size(); var f0 := forts.size()
	for e: Dictionary in q.stretches:
		var o := Stretch.new(); o.mid = _v(e.mid); o.face = _v(e.face); o.stage = int(e.stage); o.sec = place; o.place = place; o.need = maxi(roundi(e.long / 3.0), 6); o.start = maxi(roundi(o.need * (THIN if e.back.size() else THIN_BACK)), 5)
		o.back = _ints(e.back, s0); o.side = _ints(e.side, s0); o.ahead = _ints(e.ahead, s0); o.after = _ints(e.after, s0); o.path = _vs(e.path); stretches.append(o)
	for e: Dictionary in q.lines:
		var raw := _vs(e.p); var dug_ := _bays(raw, 1.4, 9.0); var of := PackedInt32Array(); var to := PackedVector2Array(); var k := 0
		for p in dug_:
			while k + 1 < raw.size() and raw[k + 1].distance_squared_to(p) < raw[k].distance_squared_to(p): k += 1
			var s := int(e.s[k]); of.append(s + s0 if s >= 0 else -1); to.append(stretches[s + s0].face if s >= 0 else Vector2.ZERO)
		lines.append(dug_); _of_line.append(of); _to.append(to)
	for e: Array in q.links: links.append(_bays(_vs(e), 1.4, 9.0)); link_from.append(0); wide.append(0)
	for e: Dictionary in q.forts:
		var f := Fort.new(); f.c = _v(e.c); f.face = e.face; f.near = _ints(e.near, s0); f.line = int(e.stage); forts.append(f)
	for e: Dictionary in q.guns: var g := Gun.new(); g.pos = at(_v(e.p)); g.yaw = e.yaw; g.s = int(e.s) + s0; g.line = stretches[g.s].stage; guns.append(g)
	for e: Dictionary in q.bays:
		var y := Bay.new(); y.kind = e.kind; y.line = 0; y.idx = int(e.s) + s0; y.out = _v(e.out); y.mid = _v(e.mid); var t := _v(e.t); y.a = y.mid - t * e.long * 0.5; y.b = y.mid + t * e.long * 0.5
		for d in 10: y.path.append(_v(e.foot) + y.out * d)
		bays.append(y)
	for e: Array in q.mortars: mortars.append(Vector3(e[0], 0, e[1]))
	for e: Array in q.marks: marks.append(at(_v(e)))
	for e: Array in q.wire: wire.append(_vs(e))
	var b := _v(q.rear.battery); for g in 4: artillery.append(at(b + Vector2((g - 1.5) * 13.0, 0)))
	for e: Array in q.rear.camp: for a in 10: camp.append(at(_v(e) + Vector2(a % 5 * 1.8 - 3.6, a / 5 * 2.0))); home.append(place)
	var tr := _bays(_vs(q.track), 0.0, 10.0); for z in range(int(tr[-1].y) + 1, 906): tr.append(Vector2(tr[-1].x, z))
	tracks.append(tr); road.append_array(tr)
	for n in range(f0, forts.size()): for g: int in HOME: var u := Gun.new(); u.line = forts[n].line; u.fort = n; u.s = forts[n].near[0]; u.pit = _turned(n, g); forts[n].guns.append(guns.size()); guns.append(u)

func _turned(n: int, pit: int) -> int: return posmod(pit + roundi(forts[n].face / TAU * PITS), PITS)
## Between two guns, on the side away from the enemy.
func stair(n: int) -> Vector2: var y := (roundi((forts[n].face + PI) / TAU * PITS - 0.5) + 0.5) * TAU / PITS; return Vector2(sin(y), -cos(y))

func _mounds() -> void:
	for f in forts:
		var top := _top(f.c)
		for j in range(-10, 11): for i in range(-10, 11):
			var q := Vector2(floorf(f.c.x) + i, floorf(f.c.y) + j); var k := int(q.y + 500) * Field.W + int(q.x + 450); var up := smoothstep(9.3, 6.3, q.distance_to(f.c))
			if up > 0.0: land.height[k] = lerpf(land.height[k], top, up); land.mask[k] = maxf(land.mask[k], up * 0.8)
func _circles() -> void: for f in forts: for a in 73: f.ring.append(f.c + Vector2.from_angle(a * TAU / 72.0) * RING)
## After the digging: guns and camps stand on the ground as it is now.
func _refit() -> void:
	for u in guns:
		if u.fort >= 0: set_up(u, u.pit); continue
		var l := lines[0]; var h := 0; var bd := 1e9; var q := Vector2(u.pos.x, u.pos.z)      # a little out of the trench towards the enemy, on the undug edge
		for n in lines.size(): for k in lines[n].size():
			var d := lines[n][k].distance_squared_to(q); if d < bd and _high(lines[n][k]) - land.ground(lines[n][k].x, lines[n][k].y) < 2.0: bd = d; l = lines[n]; h = k      # Ours: not where the trench cuts deep through the lip of a cliff
		u.pos = Vector3(l[h].x, _high(l[h]) + EYE + 0.1, l[h].y)
func _high(p: Vector2) -> float: return _base[int(p.y + 500) * Field.W + int(p.x + 450)]
func _enemy(n: int, h: int) -> Vector2: return _to[n][h] if n < _to.size() else Vector2.ZERO
func _drop(k: int, y: float) -> bool: return land.height[k] < y - 1.5
func _dig() -> void: _base = land.height.duplicate(); super()
func fort_steps(n: int) -> PackedVector2Array:
	var out := PackedVector2Array(); for h in range(0, 72, 2): out.append(forts[n].ring[h])
	return out
func fort_way(_p: Vector2) -> Array: return []

## No tree stands in a trench or where a gun looks.
func _trees() -> void:
	var gone := PackedByteArray(); gone.resize(land.wood.size()); var keep: Array[Vector3] = []
	for w: PackedVector2Array in lines + links + tracks: _mark(w)
	for y in bays: _mark(y.path); _mark(_bar(y))
	for t in land.trees:
		var p := Vector2(t.x, t.z); var c := land.cell_of(p); var k := c.y * Field.GW + c.x; var out := _in_trench(p, 4.0) > 0.0 or _fort_near(p) < 45.0
		if not out: for g in guns: var v := p - Vector2(g.pos.x, g.pos.z); if g.fort < 0 and v.length() < CLEAR and absf(wrapf(atan2(v.x, -v.y) - g.yaw, -PI, PI)) < ARC: out = true; break
		if out: stumps.append(t); land.wood[k] = 0
		else: keep.append(t)
	land.trees = keep; _dug.clear()
	for w: PackedVector2Array in lines + links: _mark(w)
	for f in forts: for j in range(-5, 6): for i in range(-5, 6): if Vector2(i, j).length() < 5.0: _dug[Vector2i(((f.c + Vector2(i, j) * 3.0) / 3.0).floor())] = true

## Trenches and wire slow whoever climbs through: told to the swarm. See flags in the shader.
func fill() -> void:
	for w in wire: for k in w.size() - 1: for a in ceili(w[k].distance_to(w[k + 1])): _flag(w[k].lerp(w[k + 1], a / w[k].distance_to(w[k + 1])), 512)
	for w in dug: for q in w: _flag(q, 256)
func _flag(q: Vector2, bit: int) -> void: var c := land.cell_of(q); land.flags[c.y * Field.GW + c.x] |= bit

func _wards() -> void:
	for y in bays:
		if y.kind != "ammo": continue
		var best: Bay; for o in bays: if o.kind == "aid" and stretches[o.idx].place == stretches[y.idx].place and not wards.any(func(w: Ward) -> bool: return aid[w.fwd] == at(o.mid)) and (best == null or o.mid.distance_to(y.mid) < best.mid.distance_to(y.mid)): best = o
		var w := Ward.new(); w.fwd = dumps.size(); w.rear = stretches[y.idx].place; w.home = y.idx; w.guards.append(y.idx); if best.idx != y.idx: w.guards.append(best.idx)
		dumps.append(at(y.mid)); aid.append(at(best.mid)); wards.append(w)
	WARD = wards.size(); var n := 0
	for y in bays: if y.kind == "rest": for a in 10: reserve_at.append(y.idx)
	for k in stretches.size():
		var e := stretches[k]; _first.append(n); n += e.path.size()
		for p in e.path:             # 8 m cells in and beside it, but not those at the foot of the cliff it stands on
			for o: Vector2 in [Vector2.ZERO, e.face * 6.0]:
				var c := cell(p + o); if c in e.cells: continue
				var low := 1e9; for j in 4: for i in 4: low = minf(low, land.ground(c % Horde.CW * 8.0 - 449.0 + i * 2.0, c / Horde.CW * 8.0 - 499.0 + j * 2.0))
				if low > _high(p) - 5.0: e.cells.append(c)
		if e.cells.is_empty(): for p in e.path: if not cell(p) in e.cells: e.cells.append(cell(p))      # all of it is on the lip: then those it runs through
	bays_n = n

## The dug line of a stretch, as runs of points.
func runs(k: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for n in lines.size():
		var run := PackedVector2Array()
		for h in lines[n].size():
			if _of_line[n][h] == k: run.append(lines[n][h])
			elif run.size(): out.append(run); run = PackedVector2Array()
		if run.size() > 1: out.append(run)
	return out

# --- the ways through the trenches: all that is dug as one net

func _weave() -> void:
	var ends := []; var all: Array[PackedVector2Array] = []; all.assign(lines + links); for y in bays: all.append(y.path); all.append(_bar(y))
	for f in forts: all.append(f.ring)
	all.append_array(tracks); var at_cell := {}
	for w in all.size():
		var last := -1
		for k in all[w].size():
			var id := _net.get_point_count(); _net.add_point(id, all[w][k]); if last >= 0: _net.connect_points(last, id)
			last = id; at_cell.get_or_add(Vector2i((all[w][k] / 4.0).floor()), []).append([id, w]); if k == 0 or k == all[w].size() - 1: ends.append([id, w, all[w][k]])
	for e: Array in ends:            # where one ends on another they are one
		var c := Vector2i((e[2] / 4.0).floor()); var best := {}
		for j in range(-1, 2): for i in range(-1, 2): for o: Array in at_cell.get(c + Vector2i(i, j), []): if o[1] != e[1]: var d := _net.get_point_position(o[0]).distance_to(e[2]); if d < 4.0 and (not best.has(o[1]) or d < best[o[1]][0]): best[o[1]] = [d, o[0]]
		for w: int in best: _net.connect_points(e[0], best[w][1])
	for y in bays: var b := _bar(y); var a := _net.get_closest_point(y.path[-1]); var c := _net.get_closest_point(b[b.size() / 2]); if a != c: _net.connect_points(a, c)
	for n in forts.size():
		var a := _net.get_closest_point(forts[n].c + stair(n) * RING)
		for r: float in [7.0, 2.0]: var id := _net.get_point_count(); _net.add_point(id, forts[n].c + stair(n) * r); _net.connect_points(a, id); a = id
		_inner.append(a)
func _inside(p: Vector2) -> int:
	for n in forts.size(): if forts[n].c.distance_to(p) < RING - 2.5: return n
	return -1
func route(_men: Garrison, here: Vector2, end: Vector2) -> PackedVector2Array:
	var a := _inside(here); var b := _inside(end); var out := PackedVector2Array(); if here.distance_to(end) < 3.0 or (a >= 0 and a == b): out.append(end); return out
	out = _net.get_point_path(_inner[a] if a >= 0 else _net.get_closest_point(here), _inner[b] if b >= 0 else _net.get_closest_point(end)); out.append(end); return out
## For tests: how many nets that do not hang together.
func nets() -> int:
	var seen := {}; var n := 0
	for id in _net.get_point_ids():
		if seen.has(id): continue
		n += 1; var q := [id]; seen[id] = true
		while q.size(): for o in _net.get_point_connections(q.pop_back()): if not seen.has(o): seen[o] = true; q.append(o)
	return n

# --- what the men ask

func _parts() -> void: pass
func steps() -> Array:
	var out := []; var spots := []
	for g in guns.size(): if guns[g].fort < 0: spots.append(Vector2(guns[g].pos.x, guns[g].pos.z)); out.append([guns[g].s, spots[-1], g])
	for n in lines.size(): for h in range(1, lines[n].size() - 1, 3):
		var p := lines[n][h]; var s := _of_line[n][h]
		if s >= 0 and fort_at(p) == null and spots.all(func(q: Vector2) -> bool: return q.distance_to(p) > 2.4): out.append([s, p, -1]); spots.append(p)
	return out
func sec_of(_x: float) -> int: return 0
func z_at(_i: int, _x: float) -> float: return 0.0
func near_line(_p: Vector2, _i: int) -> float: return 1e3
func apart(a: Vector2, b: Vector2) -> float: return a.distance_to(b)
func _on(k: int, q: Vector2) -> int:
	var e := stretches[k].path; var b := 0; for i in e.size(): if e[i].distance_squared_to(q) < e[b].distance_squared_to(q): b = i
	return b
func _off(k: int, q: Vector2) -> float: return stretches[k].path[_on(k, q)].distance_to(q)
func _best_of(q: Vector2, ok: Callable) -> int:
	var b := -1; var bd := 1e9; for k in stretches.size(): if ok.call(k): var d := _off(k, q); if d < bd: bd = d; b = k
	return b
func along(k: int, q: Vector2, _far: float) -> Vector2: return stretches[k].path[_on(k, q)]
func bay_no(k: int, q: Vector2) -> int: return _first[k] + _on(k, q)
func stretch_at(q: Vector2) -> int: return _best_of(q, func(_k: int) -> bool: return true)
func before(q: Vector2) -> int: return stretch_at(q)
func place_at(q: Vector2) -> int: return stretches[stretch_at(q)].place
func fight_at(men_: Garrison, q: Vector2) -> int: return _best_of(q, func(k: int) -> bool: return men_.lost[k] == 0 and men_.active(k))
func behind_fight(men_: Garrison, q: Vector2) -> bool: var k := stretch_at(q); return _off(k, q) > 12.0 or (men_.lost[k] == 0 and not men_.active(k))
func ward_of(q: Vector2) -> int:
	var b := 0; var bd := 1e9; for d in wards.size(): var p := dumps[wards[d].fwd]; var w := Vector2(p.x, p.z).distance_to(q); if w < bd: bd = w; b = d
	return b
func border(k: int, o: int) -> Vector2: return along(k, along(o, stretches[k].mid, 0.0), 0.0)

## Those who run go through the trenches, or they would go over a cliff: two back from the one they were in, or to the depot in the rear.
func rally(men_: Garrison, _c: Vector2, s: int) -> Vector2:
	var k := s; for i in 2: k = stretches[k].back[0] if k >= 0 and stretches[k].back.size() else -1
	var p := dumps[stretches[s].place]; return stretches[k].mid if k >= 0 and men_.lost[k] == 0 else Vector2(p.x, p.z + 9.0)
func flee(men_: Garrison, a: Vector2, b: Vector2) -> PackedVector2Array: return route(men_, a, b)
func no_rest(men_: Garrison, q: Vector2, close: bool) -> bool: var k := stretch_at(q); return _off(k, q) < 40.0 and (close or men_.lost[k] == 1)

func arrive(x: float, n: int, g: int) -> Vector3: var t := tracks[home[n]]; return at(t[maxi(t.size() - 1 - int(x * 60.0) - g / 2 * 2, 0)] + Vector2(g % 2 * 1.4, 0))
func on_road(n: int) -> Vector3: var t := tracks[home[n]]; return at(t[clampi(t.size() * (n / 20 + 1) / 8 + n % 10 / 2 * 2, 0, t.size() - 1)] + Vector2(n % 2 * 1.4, 0))
func march(from: Vector3, n: int) -> PackedVector2Array:
	var t := tracks[home[n]]; var c := Vector2(camp[n].x, camp[n].z); var f := Vector2(from.x, from.z); var a := 0; var b := 0
	for i in t.size(): if t[i].distance_squared_to(f) < t[a].distance_squared_to(f): a = i
	for i in t.size(): if t[i].distance_squared_to(c) < t[b].distance_squared_to(c): b = i
	var out := _part(t, a, b); out.append(c); return out

func safe(men_: Garrison, q: Vector2) -> bool:
	for n in forts.size(): if men_.gone[n] == 0 and q.distance_to(forts[n].c) < 28.0: return false
	for k in stretches.size(): if (men_.lost[k] == 0 or men_.push[k] >= 0.0) and _off(k, q) < 16.0: return false
	return true
func out_there(men_: Garrison, r: RandomNumberGenerator, from: Vector3, side: float, near: float, far: float) -> Vector2:
	var f := Vector2(from.x, from.z); var here := range(stretches.size()).filter(func(k: int) -> bool: return men_.lost[k] == 0 and men_.active(k) and stretches[k].mid.distance_to(f) < side * 1.4); if here.is_empty(): return f
	var e := stretches[here[r.randi() % here.size()]]; var q := e.mid + e.face.rotated(r.randf_range(-0.9, 0.9)) * r.randf_range(near, far); return Vector2(clampf(q.x, 8.0 - HALF, HALF - 8.0), clampf(q.y, -465.0, 600.0))
func columns(_men: Garrison, hz: Horde) -> void: hz.cols.fill(Vector4.ONE * 5000.0)      # the swarm is led by the ground and by the men it finds

func where(k: int) -> String: return NAMES[places[stretches[k].place]]
func trench(k: int) -> String: return ["forward", "second", "third", "last"][3 if stretches[k].back.is_empty() else mini(stretches[k].stage, 2)] + " trenches"
func near_name(p: Vector3) -> String: return where(stretch_at(Vector2(p.x, p.z)))
