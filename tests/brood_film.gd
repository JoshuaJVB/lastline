extends "res://tests/posts.gd"
## A gun Warrior stepping up to shoot and dropping back: eight pictures of one place, 0.9 s apart, on one sheet.  --test=brood_film -> _scratch/film.jpg, and one large
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.hive; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var s: Overmind.Beast = null; f.rate = 3
	while s == null:
		await get_tree().process_frame
		if f.clock > float(m.arg("from", "50")): for x in h.beasts: if x.alive and x.kind == Overmind.GUN and x.act == 1 and x.bursts > 1 and x.nest.distance_to(x.den) > 3.5: s = x; break
	f.rate = 1; var p := Vector3(s.den.x + s.nest.x, 0, s.den.y + s.nest.y) * 0.5; p.y = m.land.ground(p.x, p.z) + 1.5; var e := Vector3(9, 17, -14); cam.look_at_from_position(p + e, p + Vector3(0, 0, 3)); var t := f.clock; var sheet := Image.create(1280, 1440, false, Image.FORMAT_RGB8); var big := 0
	print("FILM brood %d at %.0f s, cover %s, edge %s, %.0f m from the line, health %d" % [s.brood, t, s.den, s.nest, f.hold_z(s.pos.x) - s.pos.y, s.hp])
	for k in 8:
		while f.clock < t + k * 0.9: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); print("FILM %.1f s: act %d, %.1f m from cover, shots so far %d, health %d" % [f.clock - t, s.act, s.pos.distance_to(s.den), h.did["shots"], s.hp])
		if s.act == 2 and big == 0 and f.clock - s.shot < 0.5: big = 1; im.save_jpg("res://_scratch/film_big.jpg", 0.88)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 2 * 640, k / 2 * 360))
	sheet.save_jpg("res://_scratch/film.jpg", 0.85); m.cam.set_tactical(true); f.paused = true; cam.look_at_from_position(p + Vector3(0, 42, 42), p + Vector3(0, 0, 8)); for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/film_high.jpg", 0.88); get_tree().quit()
