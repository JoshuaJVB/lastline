extends Node
## Frames a second in a battle that goes on, plain and new figures by turns so that whatever else loads the card hits both.  --from=45 --big=1.85 (1600x900 drawn as 3440x1440) (with --guard= --bug=)
## --vary=works: the figures stay, the lined trenches and new guns come and go instead; --vary=scenery: the ground and the woods
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var speed: float = f.rate; f.rate = 4; while f.clock < float(m.arg("from", "45")): await get_tree().process_frame
	f.rate = speed; var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); var big := float(m.arg("big", "1")); get_viewport().scaling_3d_scale = big
	var looks: Looks = f.find_children("*", "Looks", true, false)[0]; var crowd := looks.crowd; var fine := f.horde.material_override; var plain := Shapes.mat("res://shaders/xeno.gdshader"); plain.set_shader_parameter("tint", 0.0); var men := looks._worn.duplicate(); var body := Shapes.guard(); var old := load("res://shaders/guard.gdshader")
	print("FPS from %d s, %d alive, %d lying, window %s drawn at x%.2f, new men: %s" % [f.clock, f.horde.alive(), f.horde.out[5], get_viewport().size, big, men.size() > 0])
	var c := 0; var n_ := Horde.CW * Horde.CH; for k in n_: if f.horde.coarse[n_ + k] > f.horde.coarse[n_ + c]: c = k
	var thick := Vector3(c % Horde.CW * 8.0 - 446.0, 0, c / Horde.CW * 8.0 - 496.0); thick.y = m.land.ground(thick.x, thick.z)
	for v: Array in [["whole front", Vector3(0, 0, -30), 400.0], ["front trench, 110 m", Vector3(0, 0, f.plan.z_at(0, 0) - 20.0), 110.0], ["thickest crowd, 40 m", thick, 40.0]]:
		m.cam.focus = v[1]; m.cam.dist = v[2]; m.cam._place(1.0); var got := {"plain": [], "new": []}; var gpu := {"plain": [], "new": []}
		for r in 8:
			var new: bool = r % 2 == 1; var how := "new" if new else "plain"
			if m.arg("vary", "") == "works": looks.works.visible = new
			elif m.arg("vary", "") == "scenery": looks.scenery.turn(new)
			else: _figures(new, crowd, f, fine, plain, looks, men, m, body, old)
			for i in 10: await get_tree().process_frame
			for i in 70: var a := Time.get_ticks_usec(); await get_tree().process_frame; got[how].append((Time.get_ticks_usec() - a) / 1000.0); gpu[how].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		for how: String in got: got[how].sort(); gpu[how].sort(); var g: Array = got[how]; var mid: float = g[g.size() / 2]; print("FPS %s, %s: %.0f fps (middle %.1f ms, 95%% under %.1f, worst %.1f), drawing on the card %.1f ms" % [v[0], how, 1000.0 / mid, mid, g[int(g.size() * 0.95)], g[-1], gpu[how][gpu[how].size() / 2]])
	print("FPS drawn at %s" % (get_viewport().get_visible_rect().size * get_viewport().scaling_3d_scale)); f.paused = true; crowd.visible = false; f.horde.visible = false; 
	for z: float in [1.0, big]:
		get_viewport().scaling_3d_scale = z; for i in 30: await get_tree().process_frame
		var e := []; for i in 40: await get_tree().process_frame; e.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		e.sort(); print("FPS battle paused, no bugs, drawn at x%.2f: %.2f ms on the card" % [z, e[20]])
	looks.set_process(false); var t0 := Time.get_ticks_usec(); for i in 100: looks._t -= 0.016; looks._process(0.016)
	print("FPS the looks' own work on the processor: %.2f ms a frame" % ((Time.get_ticks_usec() - t0) / 100000.0)); get_tree().quit()

func _figures(new: bool, crowd: Crowd, f: Battle, fine: Material, plain: Material, looks: Looks, men: Array, m: Front, body: Mesh, old: Shader) -> void:
	crowd.visible = new; f.horde.visible = not new; f.horde.material_override = fine if new else plain; looks.set_process(new); looks._worn.clear()
	if new: looks._worn.append_array(men); looks._far = not looks._far; var p := m.cam.global_position; looks._far = p.y - m.land.ground(p.x, p.z) <= Looks.HIGH; looks._step()
	else: for w: MultiMeshInstance3D in men: w.multimesh.mesh = body; w.material_override.shader = old
