extends Node
## 3 s in each view with the field full; prints measured frame times.
func _ready() -> void:
	var m := get_parent(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(1.5).timeout
	for v in [1, 2, 4, 0]:      # 0 = tactical view, squad standing in the tide
		if v > 0: m.cam.go(KEY_0 + v)
		else:
			for q in m.squad.men: q.pos.z = -90.0; q.path.clear(); q.health = 1e6; q.noise = 1.0
			m._mode(true); m.centre(); await get_tree().create_timer(1.0).timeout
		await get_tree().create_timer(0.5).timeout
		var ts: Array[float] = []; var t0 := Time.get_ticks_usec(); var l := t0
		while l - t0 < 3000000:
			await get_tree().process_frame
			var n := Time.get_ticks_usec(); ts.append((n - l) / 1000.0); l = n
		ts.sort()
		print("BENCH n=%d view=%d alive=%d corpses=%d median=%.2fms p95=%.2fms max=%.1fms squad_kills=%d hunters=%d size=%s" % [m.tide.n, v, m.tide.alive, m.tide.corpses, ts[ts.size() / 2], ts[int(ts.size() * 0.95)], ts[-1], m.tide.bolt_kills, m.tide.hunters[0] + m.tide.hunters[1] + m.tide.hunters[2] + m.tide.hunters[3], get_viewport().get_visible_rect().size])
	get_tree().quit()
