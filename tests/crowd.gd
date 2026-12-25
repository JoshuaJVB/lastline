extends Node
## How many bugs are drawn at each distance, and that the lists hold just what the camera sees.
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; while f.clock < 20.0: await get_tree().process_frame
	var c: Crowd = f.find_children("*", "Crowd", true, false)[0]; f.paused = true
	for d: float in [30.0, 95.0, 400.0]:
		m.cam.set_tactical(true); m.cam.focus = f.hottest(); m.cam.dist = d
		for i in 40: await get_tree().process_frame
		c.count(); for i in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/crowd_%d.jpg" % d, 0.88); var want := 0; var buf := RenderingServer.multimesh_get_buffer(f.horde.multimesh.get_rid()); for i in f.horde.n: var q := Vector3(buf[i * 16 + 3], buf[i * 16 + 7], buf[i * 16 + 11]); want += int(q.y > -60.0 and m.cam.is_position_in_frustum(q))
		print("CROWD in the picture by the camera's own test: %d" % want)
		print("CROWD camera %d m off: near %d, middle %d, far %d of %d alive + %d lying" % [d, c.shown[0], c.shown[1], c.shown[2], f.horde.alive(), f.horde.out[5]])
	get_tree().quit()
