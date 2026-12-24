extends Node
## Pictures of the order preview: held on a crater rim, and held with Shift near the trench.
func ev(p: Vector2, b := 0, down := true) -> void:
	var e: InputEventMouse
	if b == 0: e = InputEventMouseMotion.new()
	else: e = InputEventMouseButton.new(); e.button_index = b; e.pressed = down
	e.position = p; e.global_position = p; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func _ready() -> void:
	var m := get_parent(); var s: Squad = m.squad; await get_tree().create_timer(0.8).timeout
	var best := Vector3.ZERO; var bd := 1e9
	for c: Vector3 in m.field.craters:
		var d := Vector2(c.x + 80, c.y - 110).length(); if d < bd and s.ground.plan(Vector2(c.x, c.y - c.z * 1.28), 4).name == "Crater rim": bd = d; best = c
	var at := Vector3(best.x, 0, best.y - best.z * 1.28); at.y = m.field.ground(at.x, at.z); m.cam.focus = at + Vector3(4, 0, 6); m.cam.dist = 38.0
	await get_tree().create_timer(0.6).timeout
	await ev(m.cam.unproject_position(at)); print("PREVIEW hover: '%s', ghosts %d" % [s.hint, s._ghosts.filter(func(g: Node3D) -> bool: return g.visible).size()])
	await ev(m.cam.unproject_position(at), MOUSE_BUTTON_RIGHT); await ev(m.cam.unproject_position(at + Vector3(-7, 0, -7)))
	print("PREVIEW held: '%s', ghosts %d" % [s.hint, s._ghosts.filter(func(g: Node3D) -> bool: return g.visible).size()])
	var spots: Array = s._ghosts.map(func(g: Node3D) -> Vector2: return Vector2(g.position.x, g.position.z))
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/preview.jpg", 0.9)
	await ev(m.cam.unproject_position(at + Vector3(-7, 0, -7)), MOUSE_BUTTON_RIGHT, false)
	var t: float = m.war.clock
	while s.men.any(func(q: Squad.Marine) -> bool: return q.order != null) and m.war.clock < t + 25.0: await get_tree().process_frame
	var worst := 0.0
	for q in s.men: worst = maxf(worst, spots.map(func(p: Vector2) -> float: return p.distance_to(Vector2(q.pos.x, q.pos.z))).min())
	print("PREVIEW the squad ended at most %.2f m from the ghosts" % worst)
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/arrived.jpg", 0.9)
	get_tree().quit()
