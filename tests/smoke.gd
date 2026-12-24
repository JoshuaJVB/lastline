extends Node
## Presses the player's own keys through Input.parse_input_event and checks what changed.
static var after_restart := false
var m: Node
func key(k: Key, hold := 0.0) -> void:
	for p in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = p; Input.parse_input_event(e)
		if p and hold > 0.0: await get_tree().create_timer(hold).timeout
		else: await get_tree().process_frame
	await get_tree().process_frame
func ck(n: String, ok: bool, v: Variant) -> void: print("SMOKE %s %s  %s" % ["PASS" if ok else "FAIL", n, v])
func mouse(b: MouseButton, p: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = p; e.position = Vector2(640, 360); Input.parse_input_event(e); await get_tree().process_frame
func _ready() -> void:
	m = get_parent(); var c: FlyCam = m.cam
	await get_tree().create_timer(1.0).timeout
	if after_restart:
		ck("R restarts the war", m.war.clock < 3.0 and m.tide.alive > 100000 and m.war.line_men(0) > 950, [m.war.clock, m.tide.alive])
		get_tree().quit(); return
	for d in [[KEY_W, "W"], [KEY_S, "S"], [KEY_A, "A"], [KEY_D, "D"], [KEY_Q, "Q"], [KEY_E, "E"]]:
		c.go(KEY_1); var p := c.position; await key(d[0], 0.25)
		var dl: Vector3 = c.basis.inverse() * (c.position - p); var wy := c.position.y - p.y
		var ok: bool = {"W": dl.z < -5, "S": dl.z > 5, "A": dl.x < -5, "D": dl.x > 5, "Q": wy < -5, "E": wy > 5}[d[1]]
		ck(d[1] + " flies", ok, dl)
	for v in [KEY_2, KEY_3, KEY_4, KEY_1]:
		var p := c.position; await key(v); ck("view %d" % (v - KEY_0), c.position.distance_to(p) > 10, c.position)
	var y := c.rotation.y; await mouse(MOUSE_BUTTON_RIGHT, true)
	var mm := InputEventMouseMotion.new(); mm.relative = Vector2(100, 0); Input.parse_input_event(mm); await get_tree().process_frame; await get_tree().process_frame
	ck("right mouse looks", absf(c.rotation.y - y) > 0.2, c.rotation.y - y); await mouse(MOUSE_BUTTON_RIGHT, false)
	var s := c.speed; await mouse(MOUSE_BUTTON_WHEEL_UP, true); ck("wheel speed", c.speed > s, c.speed)
	await key(KEY_SPACE); var t: float = m.war.clock; await get_tree().create_timer(0.3).timeout; ck("space pauses", m.war.clock == t, t); await key(KEY_SPACE)
	await get_tree().create_timer(0.3).timeout; ck("space resumes", m.war.clock > t, m.war.clock)
	await key(KEY_T); ck("T speeds up", m.rate == 2.0, m.rate)
	await key(KEY_H); ck("H hides text", not m.hud.visible, m.hud.visible)
	after_restart = true
	var e := InputEventKey.new(); e.physical_keycode = KEY_R; e.pressed = true; Input.parse_input_event(e)
