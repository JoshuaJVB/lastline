extends Node
## Logs the battle once a second to a CSV and takes shots: --shots=sec:view,sec:view  --quit_after=s  --out=name  --speed=n
var m: Node
var t0 := 0.0
var next := 0.0
var shots: Array = []
var f: FileAccess
var times: Array[float] = []
var last := 0
var busy := false
func _ready() -> void:
	m = get_parent(); m.rate = float(m.arg("speed", "1"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	f = FileAccess.open("res://_scratch/%s.csv" % m.arg("out", "watch"), FileAccess.WRITE)
	f.store_line("t,alive,ready,corpses,killed,leaked,h1,h2,h3,m1,m2,m3,ms_med,ms_p95,gpu_ms,cpu_ms")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for s in m.arg("shots", "").split(",", false): shots.append([float(s.split(":")[0]), int(s.split(":")[1])])
	if m.arg("hud", "1") == "0": for l in [m.hud, m.news, m.help]: l.hide()
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last > 0: times.append((now - last) / 1000.0)
	last = now
	var w: War = m.war; var t: Tide = m.tide
	if w.clock >= next and times.size() > 0:
		next += float(m.arg("every", "1")); times.sort()
		var vp := get_viewport().get_viewport_rid()
		f.store_line("%.1f,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%.2f,%.2f,%.2f" % [w.clock, t.alive, t.ready_count, t.corpses, t.killed, t.leaked, w.line_held(0), w.line_held(1), w.line_held(2), w.line_men(0), w.line_men(1), w.line_men(2),
			times[times.size() / 2], times[int(times.size() * 0.95)], RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp)])
		f.flush(); times.clear()
	if not busy and not shots.is_empty() and w.clock >= shots[0][0]:
		var s: Array = shots.pop_front(); m.cam.go(KEY_0 + s[1])
		m.paused = true; busy = true
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%03d_v%d.jpg" % [m.arg("out", "watch"), s[0], s[1]], 0.85)
		m.paused = false; busy = false
	if shots.is_empty() and not busy and (w.clock > float(m.arg("quit_after", "20")) or w.line_held(2) == 0): get_tree().quit()
