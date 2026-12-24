extends Node
## Bolts and bodies, measured. Walks the squad into the tide through real mouse orders and logs numbers.
## --goal=x,z  --secs=n  --shots=sec,sec
var m: Node
var errs: Array[float] = []
var seen := {}
func click(p: Vector2, b: MouseButton) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; e.position = p; Input.parse_input_event(e); await get_tree().process_frame
func _ready() -> void:
	m = get_parent(); var s: Squad = m.squad; var t: Tide = m.tide
	m.rate = float(m.arg("speed", "1"))
	await get_tree().create_timer(0.5).timeout
	var g: PackedStringArray = m.arg("goal", "-75,40").split(","); var goal := Vector2(float(g[0]), float(g[1]))
	m.cam.focus = Vector3(goal.x, 0, goal.y); await get_tree().create_timer(0.6).timeout
	await click(m.cam.unproject_position(Vector3(goal.x, m.field.ground(goal.x, goal.y), goal.y)), MOUSE_BUTTON_RIGHT)
	var secs := float(m.arg("secs", "40")); var shots: PackedStringArray = m.arg("shots", "").split(",", false); var next := 0.0; var name: String = m.arg("out", "sq")
	print("SQ t,centre_x,centre_z,speed,touching,max_overlap_m,hits,misses,bolt_kills,wasted,fps")
	while m.war.clock < secs:
		await get_tree().process_frame
		m.cam.focus = s.centre()
		if m.arg("probe", "0") == "1":         # where is the claimed xenos when its bolt lands?
			for b in s._bolts:
				if b[5] == 1 and errs.size() < 150 and m.war.clock >= b[2] + b[3] - 0.012 and not seen.has(b):
					seen[b] = 1; var a: PackedFloat32Array = t._rd.buffer_get_data(t._buf[0], b[4] * 48, 48).to_float32_array()
					if a[3] == 1.0: errs.append(Vector2(a[0], a[2]).distance_to(Vector2(b[1].x, b[1].z)))
		if m.war.clock >= next:
			next += 2.0; var sp := 0.0; var tc := 0.0; var ov := 0.0
			for q in 4: sp += s.men[q].vel.length() / 4; tc += t.contact[q].z; ov = maxf(ov, t.contact[q].w)
			var c := s.centre()
			print("SQ %.1f,%.1f,%.1f,%.2f,%d,%.2f,%d,%d,%d,%d,%d" % [m.war.clock, c.x, c.z, sp, tc, ov, s.hits, s.misses, t.bolt_kills, t.bolt_waste, Engine.get_frames_per_second()])
		if not shots.is_empty() and m.war.clock >= float(shots[0]):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%s.jpg" % [name, shots[0]], 0.88); shots.remove_at(0)
	if not errs.is_empty():
		errs.sort(); print("LAND n=%d median=%.2f p95=%.2f max=%.2f m from the xenos hit" % [errs.size(), errs[errs.size() / 2], errs[int(errs.size() * 0.95)], errs[-1]])
	if m.arg("probe", "0") == "1":             # do bodies overlap near the squad, compared with far away?
		var a: PackedFloat32Array = t._rd.buffer_get_data(t._buf[0]).to_float32_array(); var c := s.centre(); var bins := [[], []]
		for i in t.n:
			var o := i * 12
			if a[o + 3] != 1.0 or a[o + 9] > 0.5: continue
			var d := Vector2(a[o] - c.x, a[o + 2] - c.z).length()
			if d < 25.0: bins[0].append(Vector3(a[o], a[o + 2], a[o + 8]))
			elif d > 60.0 and d < 72.0 and bins[1].size() < 1500: bins[1].append(Vector3(a[o], a[o + 2], a[o + 8]))
		for q in 2:
			var bad := 0; var pts: Array = bins[q]
			for i in pts.size():
				for j in pts.size():
					if i != j and Vector2(pts[i].x - pts[j].x, pts[i].y - pts[j].y).length() < 0.6 * 0.42 * (1.8 + 0.35 * (pts[i].z + pts[j].z)): bad += 1; break
			print("OVERLAP %s: %d of %d xenos are more than 40%% inside another" % [["within 25 m", "60-72 m away"][q], bad, pts.size()])
	get_tree().quit()
