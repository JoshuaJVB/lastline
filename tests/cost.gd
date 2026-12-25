extends Node
## What the looks cost the graphics card: one frozen battle, the plain and the new figures switched back and forth.  --at=45  (with --guard= --bug=)
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); while f.clock < float(m.arg("at", "45")): await get_tree().process_frame
	f.paused = true; var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); var crowd: Crowd = f.find_children("*", "Crowd", true, false)[0]
	var plain := Shapes.mat("res://shaders/xeno.gdshader"); plain.set_shader_parameter("tint", 0.0); var fine := f.horde.material_override; var men := []; var body := Shapes.guard(); var old := load("res://shaders/guard.gdshader")
	for n: Node in f.get_children() + m.get_children(): if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.get_file() in ["man.gdshader", "trooper.gdshader"]: men.append([n.multimesh, n.material_override, n.multimesh.mesh, n.material_override.shader])
	print("COST %d alive, %d lying, window %s" % [f.horde.alive(), f.horde.out[5], get_viewport().size])
	var c := 0; var n_ := Horde.CW * Horde.CH; for k in n_: if f.horde.coarse[n_ + k] > f.horde.coarse[n_ + c]: c = k
	var thick := Vector3(c % Horde.CW * 8.0 - 446.0, 0, c / Horde.CW * 8.0 - 496.0); thick.y = m.land.ground(thick.x, thick.z)
	for v: Array in [["whole front", Vector3(0, 0, -140), 400.0], ["thickest crowd, 95 m off", thick, 95.0], ["thickest crowd, 25 m off", thick, 25.0]]:
		m.cam.focus = v[1]; m.cam.dist = v[2]; m.cam._place(1.0); var sum := {}; var way := {}
		for r in 3:
			f.find_children("*", "Looks", true, false)[0]._step(); for e in men: e[2] = e[0].mesh if e[1].shader == e[3] else e[2]
			for how: String in ["nothing", "plain", "bugs", "men", "both"]:
				var b := how == "bugs" or how == "both"; crowd.visible = b; f.horde.visible = not b and how != "nothing"; f.horde.material_override = fine if b else plain
				for e in men: var g := how == "men" or how == "both"; e[1].shader = e[3] if g else old; e[0].mesh = e[2] if g else body
				for i in 12: await get_tree().process_frame
				var a := []; var w := []; for i in 20: var t := Time.get_ticks_usec(); await get_tree().process_frame; w.append((Time.get_ticks_usec() - t) / 1000.0); a.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				a.sort(); w.sort(); sum.get_or_add(how, []).append(a[10]); way.get_or_add(how, []).append(w[10])
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/cost_%d.jpg" % v[2], 0.88); crowd.count(); for i in 6: await get_tree().process_frame
		print("COST %s: drawing, GPU ms (lowest of 3): %s | whole frame ms %s | near/middle/far %s" % [v[0], ", ".join(sum.keys().map(func(k): return "%s %.2f" % [k, sum[k].min()])), ", ".join(way.keys().map(func(k): return "%s %.1f" % [k, way[k].min()])), crowd.shown])
	get_tree().quit()
