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
			if l == h - 1 and b.men.push[k] >= 0.0 and fposmod(b.clock * 2.0, 1.0) < 0.5: c = Color(0.95, 0.80, 0.35)
			draw_rect(r, c); var n: int = b.men.by[l][k].reduce(func(a, o): return a + int(b.men.posts[o].man >= 0), 0)
			if l >= h or n > 0: draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(n), HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color(1, 1, 1, 0.9))
	for n in b.plan.forts.size():
		var k := clampi(n * 2, 0, Garrison.SECS - 1); var x := maxi(n * 2 - 1, 0) * 28; var men := b.men.men_of(Garrison.LAST, k).size(); var gone := b.men.held[k] > Garrison.LAST or (n > 0 and b.men.held[n * 2 - 1] > Garrison.LAST)
		var r := Rect2(x, 80, 26 if n % 6 == 0 else 54, 17); draw_rect(r, Color(0.55, 0.12, 0.10, 0.85) if gone else Color(0.42, 0.50, 0.33, 0.9)); draw_string(ThemeDB.fallback_font, r.position + Vector2(0, 14), str(men), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, 0.9))
