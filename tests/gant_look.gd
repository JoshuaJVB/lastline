extends "res://tests/posts.gd"
## Termagants at work: the group of them with the fewest others among it, standing and shooting: from close, from the player's height, from behind the men.  --test=gant_look [--from=90 --gant=a] -> _scratch/post_gant_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.horde; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); f.rate = 3
	while f.clock < float(m.arg("from", "90")) or (h.gants_standing() < 900 and f.clock < 260.0): await get_tree().process_frame
	f.paused = true; var rd := RenderingServer.get_rendering_device(); var got := [PackedByteArray()]; RenderingServer.call_on_render_thread(func() -> void: got[0] = rd.buffer_get_data(h._buf[0], 0, h.n * 64)); for i in 5: await get_tree().process_frame
	var a: PackedFloat32Array = got[0].to_float32_array(); var cells := {}; var spots := {}
	for i in h.n:
		var q := i * 16; if a[q + 3] != 1.0: continue
		var c := Vector2i(floori(a[q] / 12), floori(a[q + 2] / 12))
		if a[q + 9] < 0.5: cells[c] = cells.get(c, 0.0) - 0.7; continue
		var p := Vector3(a[q], a[q + 1], a[q + 2]); var off := f.hold_z(p.x) - p.z; if off < 20.0 or off > 76.0 or Vector2(a[q + 4], a[q + 6]).length() > 1.0: continue
		cells[c] = cells.get(c, 0.0) + 1.0; spots[c] = p
	var best := Vector2i(); var n := -1e9; for c in spots: if cells[c] > n: n = cells[c]; best = c
	var at: Vector3 = spots[best]; var z := f.hold_z(at.x); print("GANTLOOK at %.0f s, %d standing, score %.0f, %.0f m before the line" % [f.clock, h.gants_standing(), n, z - at.z])
	await shot("gant_near", at + Vector3(0, 1.0, 0), Vector3(6, 4, 9)); await shot("gant_mid", at + Vector3(0, 0, 8), Vector3(14, 20, 34)); await shot("gant_men", Vector3(at.x, m.land.ground(at.x, z) + 2.0, z - 20.0), Vector3(5, 13, 38)); get_tree().quit()
