extends "res://tests/posts.gd"
## The hive's shots in a running battle from where the user watches, nothing staged: six frames 0.15 s apart at the first moment with 8 in the air.  --test=spit_film -> _scratch/spit_film.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.hive; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); f.rate = 3; var most := 0
	while f.clock < 40.0 or (h._air.size() < 8 and f.clock < 120.0): await get_tree().process_frame; most = maxi(most, h._air.size())
	var p: Vector3 = f.men.pos[h._air[-1][1]]; f.rate = 1; cam.look_at_from_position(p + Vector3(12, 34, 45), p + Vector3(0, 0, -40)); if h.beasts[0].pos.y > p.z: cam.look_at_from_position(p + Vector3(12, 34, -45), p + Vector3(0, 0, 40))
	var sheet := Image.create(1280, 1080, false, Image.FORMAT_RGB8); var t := f.clock; print("FILM at %.0f s, %d in the air" % [f.clock, h._air.size()])
	for i in 6:
		while f.clock < t + 0.15 * (i + 1): await get_tree().process_frame
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360); sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	sheet.save_jpg("res://_scratch/spit_film.jpg", 0.88); get_tree().quit()
