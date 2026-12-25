extends Node
## Do bugs on their own bunch into files? Counts them in strips 2 m wide and 40 m long, against the strips within 12 m: 1 = scattered at random, more = files.
var data := PackedByteArray()
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var h := f.horde; var all := []; var tag: String = m.arg("tag", "x")
	for at: float in [45.0, 60.0, 75.0, 90.0]:
		while f.clock < at: await get_tree().process_frame
		f.paused = true; data = PackedByteArray()
		RenderingServer.call_on_render_thread(func() -> void: data = h._rd.buffer_get_data(h._buf[0]))
		while data.is_empty(): await get_tree().process_frame
		var d := data.to_float32_array(); var row := []
		for z0 in [-280, -240, -200, -160]:
			var b := PackedFloat32Array(); b.resize(200); var tot := 0
			for i in h.n:
				var k := i * 16
				if d[k + 3] == 1.0 and d[k + 12] < 0.0 and d[k + 2] >= z0 and d[k + 2] < z0 + 40 and absf(d[k]) < 200.0: b[int((d[k] + 200) / 2)] += 1; tot += 1
			var up := 0.0; var dn := 0.0
			for i in range(6, 194):
				var mean := 0.0
				for j in range(-6, 7): mean += b[i + j] / 13.0
				up += (b[i] - mean) ** 2 * 13.0 / 12.0; dn += mean
			row.append(snappedf(up / maxf(dn, 1.0), 0.1))
		all.append(row)
		if at == 60.0:
			m.cam.focus = Vector3(0, 0, -190); m.cam.dist = 170.0; m.cam._place(1.0)
			for i in 40: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/st_%s.jpg" % tag, 0.85)
		f.paused = false
	print("FIGHT streams %s, by depth from the far edge to the front: %s" % [tag, all]); get_tree().quit()
