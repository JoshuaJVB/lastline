extends Node
## The sector grid at the top right, through real mouse events.  --test=sectors -> _scratch/sectors_*.jpg
var m: Front
func ok(n: String, v: bool) -> void: print("SECTORS %s %s" % ["ok  " if v else "FAIL", n])
func to(p: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; Input.parse_input_event(e)
	for i in 5: await get_tree().process_frame
func press(p: Vector2, b: MouseButton) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new(); e.position = p; e.global_position = p; e.button_index = b; e.pressed = d; Input.parse_input_event(e); await get_tree().process_frame
func shot(n: String) -> void:
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/sectors_%s.jpg" % n, 0.85)
func heavy() -> int: return m.fight._shells.filter(func(q: Array) -> bool: return q[3]).size()
func alt(down: bool) -> void: var e := InputEventKey.new(); e.keycode = KEY_ALT; e.physical_keycode = KEY_ALT; e.pressed = down; Input.parse_input_event(e)
func _ready() -> void:
	m = get_parent()
	while m.fight.clock < 20.0: await get_tree().process_frame
	var s := m.strip; var o := s.global_position
	await to(m.cam.unproject_position(Vector3(m.fight.men.mid(2), m.land.ground(m.fight.men.mid(2), m.plan.z_at(0, m.fight.men.mid(2))), m.plan.z_at(0, m.fight.men.mid(2))))); ok("on a trench without Alt: nothing", s.on == Strip.NOTHING and not s._mark.visible); alt(true)
	for t: Vector2i in [Vector2i(2, 0), Vector2i(8, 1), Vector2i(4, 3)]:
		var x := m.fight.men.mid(t.x); var z := m.plan.z_at(t.y, x); await to(m.cam.unproject_position(Vector3(x, m.land.ground(x, z), z))); ok("mouse on the ground, sector %d line %d: %s" % [t.x + 1, t.y + 1, s.on], s.on == Vector3i(t.x, t.y, -1) and s._mark.visible)
	await shot("ground")
	var f := m.plan.forts[1]; await to(m.cam.unproject_position(Vector3(f.c.x, m.land.ground(f.c.x, f.c.y), f.c.y))); ok("mouse on a strongpoint: %s" % s.on, s.on.z == 1)
	await to(m.cam.unproject_position(Vector3(0, m.land.ground(0, -400), -400))); ok("mouse far out in front: nothing", s.on == Strip.NOTHING and not s._mark.visible)
	alt(false); var good := 0
	for k in 12: for l in 4:
		if l == 2: continue
		await to(o + Vector2(k * 28 + 13, l * 20 + 8)); var a := s._mark.get_aabb(); var fine := s.on == Vector3i(k, l, -1) and s._mark.visible and absf(a.get_center().x - m.fight.men.mid(k)) < 3.0 and a.size.x < m.plan.HALF * 2.0 / m.fight.men.SECS + Strip.WIDE * 2.0
		good += int(fine); if not fine: print("SECTORS note sector %d line %d: on %s, middle %.1f want %.1f, %.1f wide" % [k + 1, l + 1, s.on, a.get_center().x, m.fight.men.mid(k), a.size.x])
	ok("each box lights up its own trench (%d of 36)" % good, good == 36)
	await to(o + Vector2(83, 48)); ok("box of a strongpoint: %s" % s.on, s.on.z == 1); await to(o + Vector2(40, 88)); ok("box on the last line: %s" % s.on, s.on.z == 0)
	await to(o + Vector2(5 * 28 + 13, 30)); await shot("grid")
	var n := heavy(); var d := m.cam.dist; await press(o + Vector2(5 * 28 + 13, 30), MOUSE_BUTTON_WHEEL_UP); ok("the wheel still zooms over the grid", m.cam.dist < d)
	await press(o + Vector2(5 * 28 + 13, 8), MOUSE_BUTTON_LEFT); await get_tree().create_timer(0.8).timeout
	ok("click goes to sector 6, front line (x %.0f, want %.0f; %.0f m away)" % [m.cam.focus.x, m.fight.men.mid(5), m.cam.dist], absf(m.cam.focus.x - m.fight.men.mid(5)) < 2.0 and absf(m.cam.focus.z + 10.0 - m.plan.z_at(0, m.cam.focus.x)) < 2.0 and m.cam.dist == Strip.CLOSE)
	ok("the click drops no shell", heavy() == n); await shot("click")
	await press(o + Vector2(11 * 28 + 13, -8), MOUSE_BUTTON_LEFT); await get_tree().create_timer(0.8).timeout; ok("click on the number 12", absf(m.cam.focus.x - 390.0) < 3.0); get_tree().quit()
