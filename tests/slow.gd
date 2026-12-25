extends Node
## Where a step's time goes: CPU parts timed one by one, GPU read from the renderer.  --from=60
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	for at: float in [float(m.arg("from", "60"))]:
		while f.clock < at: await get_tree().process_frame
		f.horde.prof.clear(); f.horde.prof_on = true; f.paused = true; var t := {"men": 0, "command": 0, "mortars": 0, "guns": 0, "horde": 0, "draw": 0}; var fr := 0; var part := PackedInt32Array(); part.resize(Garrison.PARTS); var t0 := Time.get_ticks_usec()
		for i in 60:
			var a := Time.get_ticks_usec(); f.clock += 0.0333; f.men.step(0.0333); t.men += Time.get_ticks_usec() - a
			a = Time.get_ticks_usec(); f.men._part_of(i % Garrison.PARTS); t.command += Time.get_ticks_usec() - a; part[i % Garrison.PARTS] = maxi(part[i % Garrison.PARTS], Time.get_ticks_usec() - a)
			a = Time.get_ticks_usec(); f._mortars(0.0333); f._batteries(0.0333); t.mortars += Time.get_ticks_usec() - a
			a = Time.get_ticks_usec(); if i % 20 == 0: f.horde.guns_changed = true
			f.horde.step(0.0333); t.horde += Time.get_ticks_usec() - a
			a = Time.get_ticks_usec(); f._draw_men(); t.draw += Time.get_ticks_usec() - a
			await get_tree().process_frame; fr += 1
		var all := (Time.get_ticks_usec() - t0) / 60000.0
		for k in t: t[k] = snappedf(t[k] / 60000.0, 0.01)
		print("FIGHT slow at %d s, %d bugs: %.1f ms a frame | CPU ms %s | drawing GPU %.1f ms" % [f.clock, f.horde.alive(), all, t, RenderingServer.viewport_get_measured_render_time_gpu(rid)]); f.paused = false; f.horde.prof_on = false; print("FIGHT slow, officers' parts, worst microseconds: ", part)
		print("FIGHT slow, ms a frame per shader pass: ", f.horde.prof.keys().map(func(k): return "%s %.2f x%.1f" % [k, f.horde.prof[k][0] / 60.0, f.horde.prof[k][1] / 60.0]))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for v: Array in [["whole front", Vector3(0, 0, -30), 400.0], ["at the front trench", Vector3(0, 0, f.plan.z_at(0, 0) - 20.0), 110.0]]:
		m.cam.focus = v[1]; m.cam.dist = v[2]; m.cam._place(1.0); var ms := []
		for i in 300: var a := Time.get_ticks_usec(); await get_tree().process_frame; ms.append((Time.get_ticks_usec() - a) / 1000.0)
		ms.sort(); print("FIGHT frames, %s, %d bugs + %d lying, window %s: middle %.1f ms, 95%% under %.1f, worst %.1f" % [v[0], f.horde.alive(), f.horde.out[5], get_viewport().size, ms[150], ms[285], ms[-1]])
	get_tree().quit()
