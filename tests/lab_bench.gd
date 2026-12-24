extends Node
## Frame times of the lab at normal speed over a whole battle, and how it ended.  --secs=n --shots=t1,t2
func _ready() -> void:
	var m: Lab = get_parent(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var ts: Array[float] = []; var l := Time.get_ticks_usec()
	var shots := Array(m.arg("shots", "").split(",", false)).map(func(s): return float(s))
	while m.clock < float(m.arg("secs", "180")) and (m.led_side < 0 or m.sides[m.led_side].lost_at < 0.0):
		await get_tree().process_frame
		var n := Time.get_ticks_usec(); if m.clock > 3.0: ts.append((n - l) / 1000.0)
		l = n
		if shots and m.clock > shots[0]: get_viewport().get_texture().get_image().save_jpg("res://_scratch/wide_%d.jpg" % int(shots.pop_front()), 0.88)
	ts.sort()
	print("LABBENCH frame median %.2f ms, p95 %.2f, max %.1f | led %d, t=%d lost %.0f / %.0f men %d / %d waves %s" % [ts[ts.size() / 2], ts[int(ts.size() * 0.95)], ts[-1], m.led_side, m.clock, m.sides[0].lost_at, m.sides[1].lost_at, m.sides[0].alive(), m.sides[1].alive(), m.sizes])
	get_tree().quit()
