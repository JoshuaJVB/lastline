extends Node
## The side-by-side test through the player's own keys and mouse, then R (restart) and L (the whole front).
static var stage := 0
var m: Node
func key(k: Key, hold := 0.0) -> void:
	for p in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = p; Input.parse_input_event(e)
		if p and hold > 0.0: await get_tree().create_timer(hold).timeout
		else: await get_tree().process_frame
	await get_tree().process_frame
func last(k: Key) -> void:      # the scene is gone after this one: nothing may wait
	var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e)
func ck(n: String, ok: bool, v: Variant) -> void: print("LABKEYS %s %s  %s" % ["PASS" if ok else "FAIL", n, v])
func mouse(b: MouseButton, at: Vector2) -> void:
	for p in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = p; e.position = at; e.global_position = at; Input.parse_input_event(e); await get_tree().process_frame
func war(s: float) -> void:
	var t: float = m.clock + s
	while m.clock < t: await get_tree().process_frame
func _ready() -> void:
	m = get_parent()
	if stage == 2:
		await get_tree().create_timer(3.0).timeout; ck("L opens the whole front", m is Main and m.tide.alive > 40000, m.tide.alive); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout
	if stage == 1:
		ck("R restarts", m.clock < 4.0 and m.sides[0].alive() == 45 and m.swarm.alive(0) > 200, [m.clock, m.sides[0].alive(), m.swarm.alive(0)])
		stage = 2; last(KEY_L); return
	var c: FlyCam = m.cam
	for d in [[KEY_W, Vector2(0, -1)], [KEY_S, Vector2(0, 1)], [KEY_A, Vector2(-1, 0)], [KEY_D, Vector2(1, 0)]]:
		await key(KEY_C); var f := c.focus; await key(d[0], 0.4); var g := Vector2(c.focus.x - f.x, c.focus.z - f.z); ck("pan " + OS.get_keycode_string(d[0]), g.dot(d[1]) > 3.0, g)
	await key(KEY_C); var ds := c.dist; await mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(300, 200)); ck("wheel zooms", c.dist < ds, [ds, c.dist])
	var tn := c.turn; await key(KEY_E, 0.3); ck("E turns", absf(c.turn - tn) > 0.05, c.turn - tn); await key(KEY_C)
	await key(KEY_F); ck("F free camera", not c.tactical, c.tactical); await key(KEY_F); await key(KEY_C)
	await key(KEY_V); ck("V shows who is led", m.tint, m.tint); await key(KEY_V)
	await key(KEY_H); ck("H hides text", not m.top.visible, m.top.visible); await key(KEY_H)
	await key(KEY_SPACE); var t: float = m.clock; await get_tree().create_timer(0.3).timeout; ck("space pauses", m.clock == t, t); await key(KEY_SPACE)
	await key(KEY_T); ck("T speeds up", m.rate == 2.0, m.rate)
	var w: Dictionary = m.warriors[0]; var s: int = w.side
	while m.clock < 45.0: await get_tree().process_frame
	var led: int = m.swarm.led(s); ck("bugs are led before", led > 500, led)
	await get_tree().create_timer(1.0).timeout
	await mouse(MOUSE_BUTTON_LEFT, c.unproject_position(w.body.position)); await war(1.4)
	ck("click kills the Warrior", not w.alive, w.pos); var sh: int = m.swarm.shocked(s); await war(0.4); sh = maxi(sh, m.swarm.shocked(s)); ck("his bugs mill about", sh > 300, sh)
	await war(8.0); ck("then they charge alone", m.swarm.shocked(s) < 50 and m.swarm.led(s) < 50, [m.swarm.shocked(s), m.swarm.led(s)])
	ck("the other side never noticed", m.swarm.shocked(1 - s) == 0, m.swarm.shocked(1 - s))
	while not w.alive or m.swarm.led(s) < 300:
		await get_tree().process_frame
		if m.clock > 120.0: break
	ck("a new Warrior links them again", w.alive and m.swarm.led(s) > 300, [m.clock, m.swarm.led(s)])
	stage = 1; last(KEY_R)
