extends Node
## What is ground worth? Puts the squad on a rim, or on flat ground beside it, in the path of the tide, and times them.
## --kind=rim|flat|trench  --i=n (which one)
func _ready() -> void:
	var m := get_parent(); var s: Squad = m.squad; m.rate = 4.0; await get_tree().create_timer(0.4).timeout
	var kind: String = m.arg("kind", "rim"); var idx := int(m.arg("i", "0")); var spots: Array = []
	for c: Vector3 in m.field.craters:
		var at := Vector2(c.x, c.y - c.z * 1.28)
		if absf(c.x) > 330.0 or c.y > -20.0 or c.y < -70.0 or s.ground.plan(at, 4, Vector2(0, -1)).name != "Crater rim": continue
		for dx: float in [16.0, -16.0, 22.0, -22.0]:
			var f := at + Vector2(dx, 0)
			if s.ground.plan(f, 4, Vector2(0, -1)).name == "": spots.append([at, f]); break
	var at: Vector2 = spots[idx % spots.size()][0 if kind == "rim" else 1]
	if kind == "trench": at = Vector2(at.x, m.field.line_z(0, at.x))
	var pl := s.ground.plan(at, 4, Vector2(0, -1), kind.begins_with("flat"))
	for i in 4: s.men[i].pos = Vector3(pl.slots[i].x, m.field.footing(pl.slots[i].x, pl.slots[i].y), pl.slots[i].y); s.men[i].face = pl.faces[i]
	s.halt(); m.cam.focus = s.centre(); var hit := -1.0; var down := -1.0; var shot := false
	while not s.standing().is_empty() and m.war.clock < 70.0:
		await get_tree().process_frame
		for q in s.men: if q.health < 100.0 and hit < 0.0: hit = m.war.clock
		if s.standing().size() < 4 and down < 0.0: down = m.war.clock
		if hit > 0.0 and not shot and m.war.clock > hit + 4.0 and m.arg("pic", "0") == "1":
			shot = true; m.cam.dist = 40.0; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/hold_%s%d.jpg" % [kind, idx], 0.88)
	print("HOLD %s %d at %s of %d spots: first blow %.1f, first man down +%.1f, all down +%.1f, kills %d" % [pl.name if pl.name != "" else "flat", idx, at.round(), spots.size(), hit, down - hit, m.war.clock - hit, m.tide.bolt_kills])
	get_tree().quit()
