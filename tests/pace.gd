extends Node
## Speed of the build as it is, nothing switched on or off: three views, 240 frames each.  --from=45 --big=1.85
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var speed: float = f.rate; f.rate = 4
	while f.clock < float(m.arg("from", "45")): await get_tree().process_frame
	f.rate = speed; get_viewport().scaling_3d_scale = float(m.arg("big", "1")); var c := 0; var n := Horde.CW * Horde.CH
	for k in n: if f.horde.coarse[n + k] > f.horde.coarse[n + c]: c = k
	var thick := Vector3(c % Horde.CW * 8.0 - 446.0, 0, c / Horde.CW * 8.0 - 496.0); thick.y = m.land.ground(thick.x, thick.z)
	for v: Array in [["whole front", Vector3(0, 0, -30), 400.0], ["front trench", Vector3(0, 0, f.plan.z_at(0, 0) - 20.0), 110.0], ["thickest crowd", thick, 40.0]]:
		m.cam.focus = v[1]; m.cam.dist = v[2]; m.cam._place(1.0); for i in 30: await get_tree().process_frame
		var g := []; for i in 240: var a := Time.get_ticks_usec(); await get_tree().process_frame; g.append((Time.get_ticks_usec() - a) / 1000.0)
		g.sort(); print("PACE at %d s, %d bugs, %s: %.0f fps, middle %.1f ms, 95%% under %.1f, 99%% under %.1f, worst %.1f" % [f.clock, f.horde.alive(), v[0], 1000.0 / g[120], g[120], g[228], g[237], g[239]])
	get_tree().quit()
