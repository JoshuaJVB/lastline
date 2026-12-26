extends "res://tests/posts.gd"
## The hive's shots on their way and bursting, seen from behind the man they are meant for.  --test=spit_look -> _scratch/post_spit_1..2.jpg and post_burst_1..2.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.hive; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); f.rate = 3; var n := 0
	while n < 2 and f.clock < 200.0:
		await get_tree().process_frame
		if h._air.size() < 3 + n: continue
		var a: Array = h._air[-1]; var p := f.men.pos[a[1]]; var left: float = a[0] - h.clock; if left < 0.3 or left > 0.8 or f.men.state[a[1]] != Garrison.POST: continue
		n += 1; f.rate = 1; var s: Overmind.Beast = null; for b in h.beasts: if b.alive and b.kind == 1 and b.prey == a[1]: s = b
		if s == null: n -= 1; f.rate = 3; continue
		var way := (Vector3(s.pos.x, 0, s.pos.y) - Vector3(p.x, 0, p.z)).normalized(); cam.look_at_from_position(p - way * 11.0 + Vector3(0, 6.0, 0) + way.cross(Vector3.UP) * 4.0, p + way * 25.0 + Vector3(0, 1, 0)); f.fixed = 0.0
		while h.clock < a[0] - 0.12: await get_tree().process_frame
		for i in 2: await get_tree().process_frame
		var im := get_viewport().get_texture().get_image(); im.save_jpg("res://_scratch/post_spit_%d.jpg" % n, 0.88); print("SPIT %d at %.0f s, %.0f m, in the air %d" % [n, f.clock, p.distance_to(Vector3(s.pos.x, s.y, s.pos.y)), h._air.size()])
		while h.clock < a[0] + 0.15: await get_tree().process_frame
		for i in 2: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/post_burst_%d.jpg" % n, 0.88); f.rate = 3
	get_tree().quit()
