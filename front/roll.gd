class_name Roll extends Strip
## The same for a defence of any shape (Siting): under the name of each position a row of boxes for every depth of it, the trenches first, then the strongpoints, framed.
## What the mouse is on: position, stretch (or -1), strongpoint (or -1).
var _all: Array = []         # [rect, what]
var _names: Array = []       # [where, which position]
const HIGH := 19.0
func _init(battle: Battle) -> void:
	super(battle); var p := b.plan as Siting; var y := 0.0
	for n in p.places.size():
		_names.append([Vector2(0, y + 13), n]); y += 17.0
		var mine := range(p.stretches.size()).filter(func(k: int) -> bool: return p.stretches[k].place == n); var deep: int = mine.reduce(func(a: int, k: int) -> int: return maxi(a, p.stretches[k].stage), 0)
		for l in deep + 1:
			var x := 0.0; var row := mine.filter(func(k: int) -> bool: return p.stretches[k].stage == l); row.sort_custom(func(a: int, c: int) -> bool: return p.stretches[a].mid.x < p.stretches[c].mid.x)
			for k: int in row: _all.append([Rect2(x, y, 24, HIGH - 3), Vector3i(n, k, -1)]); x += 26.0
			x += 6.0
			for f in p.forts.size(): if p.stretches[p.forts[f].near[0]].place == n and p.forts[f].line == l: _all.append([Rect2(x, y, 24, HIGH - 3), Vector3i(n, -1, f)]); x += 27.0
			y += HIGH
		y += 5.0
	custom_minimum_size = Vector2(336, y)
func _has_point(p: Vector2) -> bool: return Rect2(Vector2.ZERO, custom_minimum_size).has_point(p)
func _box_at(p: Vector2) -> Vector3i:
	for e: Array in _all: if (e[0] as Rect2).grow(1.0).has_point(p): return e[1]
	return NOTHING
func _trench_at(p: Vector3) -> Vector3i:
	var q := Vector2(p.x, p.z); var s := b.plan as Siting
	for n in s.forts.size(): if s.forts[n].c.distance_to(q) < Defence.RING + 4.0: return Vector3i(s.stretches[s.forts[n].near[0]].place, -1, n)
	var k := s.stretch_at(q); return Vector3i(s.stretches[k].place, k, -1) if s._off(k, q) < NEAR else NOTHING
func _place(t: Vector3i) -> Vector2: return b.plan.stretches[t.y].mid
func _ways() -> Array[PackedVector2Array]: return (b.plan as Siting).runs(on.y)
func _draw() -> void:
	var font := ThemeDB.fallback_font; var m := b.men; var p := b.plan as Siting
	for e: Array in _names: draw_string(font, e[0], Siting.NAMES[p.places[e[1]]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.93, 0.55) if e[1] == on.x else Color(1, 1, 1, 0.85))
	for e: Array in _all:
		var r: Rect2 = e[0]; var t: Vector3i = e[1]; var fort := t.z >= 0; var gone := m.gone[t.z] == 1 if fort else m.lost[t.y] == 1; var n: int = m.inside(t.z).size() if fort else m.men_of(t.y).size()
		var c := Color(0.55, 0.12, 0.10, 0.9) if gone else Color(0.42, 0.50, 0.33, 0.9)
		if not fort and not gone: c = c.lerp(Color(0.92, 0.48, 0.08, 0.95), clampf((0.75 - m.nerve_at(t.y)) / 0.65, 0.0, 1.0))      # the more frightened, the more orange
		if not fort and m.push[t.y] >= 0.0 and fposmod(b.clock * 2.0, 1.0) < 0.5: c = Color(0.95, 0.80, 0.35)
		draw_rect(r, c); if fort: draw_rect(r, Color(0.95, 0.80, 0.35) if m.cut[t.z] else Color(0.05, 0.05, 0.05), false, 2.0)
		if not gone or n > 0: draw_string(font, r.position + Vector2(0, 12), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(1, 1, 1, 0.9))
		if not gone: _bar(r, m.supply(t.z if fort else t.y, fort))
		if t == on: draw_rect(r.grow(1.5), Color(1.0, 0.95, 0.5), false, 3.0)
