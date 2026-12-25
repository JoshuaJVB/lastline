class_name Strip extends Control
## The state of the front at a glance: 12 sectors, four lines, and the strongpoints behind them. Enemy at the top.
var b: Battle
func _init(battle: Battle) -> void: b = battle; custom_minimum_size = Vector2(336, 104); mouse_filter = MOUSE_FILTER_IGNORE
func _process(_d: float) -> void: queue_redraw()
func _draw() -> void:
	for k in Garrison.SECS:
		var h := b.men.held[k]
		for l in Defence.LINES - 1:
			var r := Rect2(k * 28, l * 20, 26, 17); var c := Color(0.55, 0.12, 0.10, 0.85) if l < h else Color(0.42, 0.50, 0.33, 0.9)
			if l >= h: c = c.lerp(Color(0.92, 0.48, 0.08, 0.95), clampf((0.75 - b.men.nerve_at(l, k)) / 0.65, 0.0, 1.0))      # the more frightened, the more orange
			if l == h - 1 and b.men.push[k] >= 0.0 and fposmod(b.clock * 2.0, 1.0) < 0.5: c = Color(0.95, 0.80, 0.35)
			draw_rect(r, c); var n: int = b.men.by[l][k].reduce(func(a, o): return a + int(b.men.posts[o].man >= 0), 0)
			if l >= h or n > 0: draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(n), HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color(1, 1, 1, 0.9))
			if l >= h: _bar(r, b.men.supply(l, k))
	for n in b.plan.forts.size():      # on the last line a bar over its three sectors, on the third a box where it stands
		var back := b.plan.forts[n].line == Garrison.LAST; var men := b.men.inside(n).size(); var gone := b.men.gone[n] == 1 or (back and range(Garrison.SECS).any(func(k): return Garrison.fort_of(k) == n and b.men.held[k] > Garrison.LAST))
		var r := Rect2(n / 2 * 84, 80, 82, 17) if back else Rect2(n / 2 * 84 + 71, 39, 24, 19); draw_rect(r, Color(0.55, 0.12, 0.10, 0.95) if gone else Color(0.42, 0.50, 0.33, 0.95)); if not back: draw_rect(r, Color(0.95, 0.80, 0.35) if b.men.cut[n] else Color(0.1, 0.1, 0.1), false, 2.0)
		draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(men), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, 0.9)); if not gone: _bar(r, b.men.supply(-1, n))
## How much the machine guns there still have: a thin line along the bottom, red when it runs short.
func _bar(r: Rect2, v: float) -> void:
	if v >= 0.0: draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 3), Color(0.1, 0.1, 0.1, 0.8)); draw_rect(Rect2(r.position.x + 1, r.end.y - 3, (r.size.x - 2) * v, 3), Color(0.95, 0.85, 0.45) if v > 0.25 else Color(1.0, 0.25, 0.15))
