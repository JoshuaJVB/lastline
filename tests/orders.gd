extends Node
## Selection, move orders and tactical camera through the player's own mouse and keys.
var m: Node
func ck(n: String, ok: bool, v: Variant) -> void: print("SMOKE %s %s  %s" % ["PASS" if ok else "FAIL", n, v])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func key(k: Key, hold := 0.0) -> void:
	for p in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = p; Input.parse_input_event(e)
		if p and hold > 0.0: await wait(hold)
		else: await get_tree().process_frame
	await get_tree().process_frame
func btn(b: MouseButton, p: bool, at: Vector2, shift := false) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = p; e.position = at; e.shift_pressed = shift; Input.parse_input_event(e); await get_tree().process_frame
## A clear spot near p with no useful ground around it, so the order goes exactly where it is clicked.
func flat(p: Vector2) -> Vector2:
	for r in 30:
		for k in 12:
			var q := p + Vector2.from_angle(k * TAU / 12) * r; var ok := true
			for d: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]: ok = ok and m.squad.ground.plan(q + d, 4).name == ""
			if ok: return q
	return p
func arrive() -> void:
	var t: float = m.war.clock
	while m.squad.men.any(func(x: Squad.Marine) -> bool: return x.order != null) and m.war.clock < t + 15.0: await get_tree().process_frame
func ids() -> Array: return m.squad.selected().map(func(x: Squad.Marine) -> int: return x.id)
func scr(i: int) -> Vector2: return m.cam.unproject_position(m.squad.men[i].pos + Vector3(0, 1.2, 0))
func _ready() -> void:
	m = get_parent(); await wait(1.0); var s: Squad = m.squad
	ck("whole squad selected at start", ids().size() == 4, ids())
	await btn(MOUSE_BUTTON_LEFT, true, scr(2)); await btn(MOUSE_BUTTON_LEFT, false, scr(2)); ck("click selects one", ids() == [2], ids())
	await btn(MOUSE_BUTTON_LEFT, true, scr(0), true); await btn(MOUSE_BUTTON_LEFT, false, scr(0), true); ck("shift-click adds", ids().size() == 2, ids())
	await key(KEY_4); ck("key 4", ids() == [3], ids())
	var a := scr(0) + Vector2(-25, -30); var b := scr(1) + Vector2(12, 30)
	await btn(MOUSE_BUTTON_LEFT, true, a)
	var mv := InputEventMouseMotion.new(); mv.position = b; Input.parse_input_event(mv); await get_tree().process_frame
	ck("drag box shows", s._box.visible, s._box.size); await btn(MOUSE_BUTTON_LEFT, false, b); ck("drag selects 1 and 2", ids() == [0, 1], ids())
	var was: Array = s.men.map(func(x: Squad.Marine) -> Vector3: return x.pos)
	var fl := flat(Vector2(-85, 126)); var goal := Vector3(fl.x, 0, fl.y); goal.y = m.field.ground(goal.x, goal.z); var at: Vector2 = m.cam.unproject_position(goal)
	await btn(MOUSE_BUTTON_RIGHT, true, at); await btn(MOUSE_BUTTON_RIGHT, false, at); await arrive()
	var mid: Vector3 = (s.men[0].pos + s.men[1].pos) * 0.5
	ck("right click moves the selected", Vector2(mid.x - goal.x, mid.z - goal.z).length() < 1.5, [mid, goal])
	ck("the others stay", s.men[2].pos.distance_to(was[2]) < 0.1 and s.men[3].pos.distance_to(was[3]) < 0.1, s.men[2].pos.distance_to(was[2]))
	await key(KEY_5); ck("key 5", ids().size() == 4, ids())
	var at2 := func(x: float, z: float) -> Vector2: return m.cam.unproject_position(Vector3(x, m.field.ground(x, z), z))
	var fq := flat(Vector2(-78, 124)); await btn(MOUSE_BUTTON_RIGHT, true, at2.call(fq.x, fq.y)); await btn(MOUSE_BUTTON_RIGHT, false, at2.call(fq.x + 10.0, fq.y)); await arrive()
	var xs: Array = s.men.map(func(x: Squad.Marine) -> float: return x.pos.x); var zs: Array = s.men.map(func(x: Squad.Marine) -> float: return x.pos.z)
	ck("pulling east makes them face east", s.men.all(func(x: Squad.Marine) -> bool: return x.face.x > 0.95) and xs.max() - xs.min() < 1.5 and zs.max() - zs.min() > 6.0, [s.men[0].face, xs.max() - xs.min(), zs.max() - zs.min()])
	await btn(MOUSE_BUTTON_RIGHT, true, at2.call(-88, 140)); await btn(MOUSE_BUTTON_RIGHT, false, at2.call(-88, 140)); ck("right click advances", s.men[0].order != null and not s.men[0].order.run, "")
	var dc := InputEventMouseButton.new(); dc.button_index = MOUSE_BUTTON_RIGHT; dc.pressed = true; dc.double_click = true; dc.position = at2.call(-88, 140); Input.parse_input_event(dc); await get_tree().process_frame
	ck("double right click runs", s.men[0].order != null and s.men[0].order.run, ""); await btn(MOUSE_BUTTON_RIGHT, false, at2.call(-88, 140))
	await btn(MOUSE_BUTTON_RIGHT, true, at2.call(-75, 130), true); await btn(MOUSE_BUTTON_RIGHT, false, at2.call(-75, 130), true); ck("shift right click runs", s.men[0].order.run, "")
	var names := {}
	for q: Vector2 in [Vector2(-75, 159), Vector2(-60, m.field.line_z(1, -60)), Vector2(-75, 161)]: names[s.ground.plan(q, 4).name] = 1
	for c: Vector3 in m.field.craters: names[s.ground.plan(Vector2(c.x, c.y - c.z * 1.28), 4).name] = 1
	ck("gate, trench and rim are found", names.has("Gate") and names.has("Trench") and names.has("Crater rim"), names.keys())
	var f: Vector3 = m.cam.focus; await key(KEY_W, 0.3); ck("W pans", m.cam.focus.z < f.z - 5, m.cam.focus - f)
	await key(KEY_C); ck("C centres", m.cam.focus.distance_to(s.centre()) < 1.5, m.cam.focus.distance_to(s.centre()))
	var d: float = m.cam.dist; await btn(MOUSE_BUTTON_WHEEL_UP, true, at); ck("wheel zooms", m.cam.dist < d, m.cam.dist)
	var t: float = m.cam.turn; await key(KEY_E, 0.3); ck("E turns", m.cam.turn > t, m.cam.turn)
	await key(KEY_F); ck("F frees the camera", not m.cam.tactical and not s.active, m.help.text.left(8)); await key(KEY_F); ck("F returns", m.cam.tactical, "")
	# Through the wall: from in front of it to behind it, which only works through a gate.
	s.select([0]); s.order_move(Vector2(-20, 185), Vector2.ZERO, true); var ok := true; m.rate = 4.0
	var t9: float = m.war.clock
	while m.war.clock < t9 + 30.0:
		await get_tree().process_frame; var p := Vector2(s.men[0].pos.x, s.men[0].pos.z)
		if m.field.blocked(p): ok = false
		if s.men[0].order == null: break
	ck("walks through the gate, not the wall", ok and s.men[0].pos.z > 183, s.men[0].pos)
	get_tree().quit()
