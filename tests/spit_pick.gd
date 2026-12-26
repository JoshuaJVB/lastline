extends "res://tests/posts.gd"
## The looks a hive shot can have, one frozen moment, staged: seven shots on their way to one stretch of trench and one bursting.  --test=spit_pick -> _scratch/pick_<near|high>_<look>.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.hive; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); f.rate = 3
	while f.clock < 45.0 or h._air.is_empty() or f.men.state[h._air[-1][1]] != Garrison.POST: await get_tree().process_frame
	var a: Array = h._air[-1]; var p := f.men.pos[a[1]]; var s: Overmind.Beast = null
	for b in h.beasts: if b.alive and b.kind == 1 and (s == null or b.pos.distance_to(Vector2(p.x, p.z)) < s.pos.distance_to(Vector2(p.x, p.z))): s = b
	var from := Vector3(s.pos.x, s.y + 2.5, s.pos.y); var way := Vector3(from.x - p.x, 0, from.z - p.z).normalized(); var side := way.cross(Vector3.UP); f.paused = true
	for i in 7:
		var k := f._si; var q := (0.45 + 0.08 * i) * p.distance_to(from) / Overmind.FLY; f.spit(from + side * (i % 3 - 1) * 5.0, p + side * (i * 37 % 7 - 3) * 3.0, p.distance_to(from) / Overmind.FLY); for e in 6: var c := f._sp.get_instance_custom_data(k + e); f._sp.set_instance_custom_data(k + e, Color(c.r - q, c.g, c.b, c.a))
	var j := f._bi; f.splash(p + way * 3.0 + side * 5.0 + Vector3(0, 0.8, 0)); f._bl.set_instance_custom_data(j, Color(f.clock - 0.2, 1.5, 2.4, 0.8))
	for v: Array in [["near", p - way * 11.0 + Vector3(0, 6, 0) + side * 4.0, p + way * 25.0 + Vector3(0, 1, 0)], ["high", p - way * 40.0 + Vector3(0, 32, 0) + side * 12.0, p + way * 35.0]]:
		cam.look_at_from_position(v[1], v[2])
		for look in 4:
			for x in f._mats: if x.shader.resource_path.contains("spit") or x.shader.resource_path.contains("blast"): x.set_shader_parameter("look", look)
			for i in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/pick_%s_%d.jpg" % [v[0], look], 0.9)
	print("PICK at %.0f s, %.0f m" % [f.clock, p.distance_to(from)]); get_tree().quit()
