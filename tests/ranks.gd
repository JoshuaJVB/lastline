extends Node
## Marches the squad along a route and measures how well it keeps formation. --run=1 to run it. --film=1 saves frames.
func _ready() -> void:
	var m := get_parent(); var s: Squad = m.squad; await get_tree().create_timer(0.5).timeout
	var run: bool = m.arg("run", "0") == "1"; var film: bool = m.arg("film", "0") == "1"; var k := 0; var nf := 0.0
	for leg: Array in [["open ground", Vector2(-120, 105)], ["trench", Vector2(-115, m.field.line_z(1, -115))], ["through the gate", Vector2(-75, 190)]]:
		s.select([0, 1, 2, 3]); s.order_move(leg[1], Vector2.ZERO, run); var t0: float = m.war.clock; var gaps: Array[float] = []; var err: Array[float] = []; var name: String = s.men[0].order.name; var near := 99.0
		while s.men[0].order != null and m.war.clock - t0 < 45.0:
			await get_tree().process_frame
			m.cam.focus = s.centre(); m.cam.dist = 34.0
			var o: Ranks = s.men[0].order
			if o == null: break
			for i in 4:
				var p := Vector2(o.men[i].pos.x, o.men[i].pos.z)
				if o.age > 1.5 and not o.closing: err.append(p.distance_to(o.place(i)))
				for j in range(i + 1, 4): near = minf(near, p.distance_to(Vector2(o.men[j].pos.x, o.men[j].pos.z)))
			if film and m.war.clock >= nf and k < 200:
				nf = m.war.clock + 0.2; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(640, 360); im.save_jpg("res://_scratch/film_%03d.jpg" % k, 0.8); k += 1
		err.sort(); var off := 0.0
		for q in s.men: off = maxf(off, 0.0 if q.order == null else Vector2(q.pos.x, q.pos.z).distance_to(q.spot))
		print("RANKS %s (%s): %.1fs, off his place median %.2f p95 %.2f m, closest two men %.2f m, unfinished %.2f" % [leg[0], name, m.war.clock - t0, err[err.size() / 2] if err.size() > 0 else -1.0, err[int(err.size() * 0.95)] if err.size() > 0 else -1.0, near, off])
	get_tree().quit()
