extends Node
## 3 s in each view with the field full; prints measured frame times.
func _ready() -> void:
	var m := get_parent(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(1.5).timeout
	for v in [1, 2, 4]:
		m.cam.go(KEY_0 + v)
		await get_tree().create_timer(0.5).timeout
		var ts: Array[float] = []; var t0 := Time.get_ticks_usec(); var l := t0
		while l - t0 < 3000000:
			await get_tree().process_frame
			var n := Time.get_ticks_usec(); ts.append((n - l) / 1000.0); l = n
		ts.sort()
		print("BENCH n=%d view=%d alive=%d corpses=%d median=%.2fms p95=%.2fms size=%s" % [m.tide.n, v, m.tide.alive, m.tide.corpses, ts[ts.size() / 2], ts[int(ts.size() * 0.95)], get_viewport().get_visible_rect().size])
	get_tree().quit()
