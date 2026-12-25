extends Node
## Presses every key of the new ground through the real input path.
static var round_ := 0
var bad := 0
func key(k: Key) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e)
		for i in 2: if is_inside_tree(): await get_tree().process_frame
func ok(n: String, v: bool) -> void: print("FRONT %s %s" % ["ok  " if v else "FAIL", n]); bad += int(not v)
func _ready() -> void:
	var m: Front = get_parent(); round_ += 1
	if round_ == 2:
		ok("N gives another land", Front.number == 2 and m.fight.clock < 5.0); get_tree().quit(); return
	await key(KEY_V); ok("V shows gun cover", m.view == 1 and m._over[0].visible and not m._over[3].visible)
	await key(KEY_V); ok("V shows dead ground", m.view == 2 and m._over[3].visible and not m._over[0].visible)
	await key(KEY_V); ok("V off", m.view == 0 and not m._over[0].visible and not m._over[4].visible)
	await key(KEY_H); ok("H hides text", not m.help.visible); await key(KEY_H); ok("H shows text", m.help.visible)
	await key(KEY_F); ok("F free camera", not m.cam.tactical); await key(KEY_F); ok("F back", m.cam.tactical)
	await key(KEY_2); await get_tree().create_timer(1.5).timeout; ok("2 puts you in the front trench (camera %.1f m from it, %.1f m above the floor)" % [absf(m.plan.near_line(Vector2(m.cam.position.x, m.cam.position.z), 0)), m.cam.position.y - m.land.ground(m.cam.position.x, m.cam.position.z)], absf(m.plan.near_line(Vector2(m.cam.position.x, m.cam.position.z), 0)) < 12.0)
	await key(KEY_C); ok("C whole front", m.cam.tactical and m.cam.dist > 300.0)
	await key(KEY_J); ok("J goes to the fighting", m.cam.dist < 100.0)
	var was := m.fight.inflow; await key(KEY_EQUAL); ok("+ more bugs", m.fight.inflow == was + 100.0); await key(KEY_MINUS); ok("- fewer", m.fight.inflow == was)
	await key(KEY_T); ok("T twice the speed", m.fight.rate == 2.0); await key(KEY_T); await key(KEY_T); ok("T back to normal", m.fight.rate == 1.0)
	await key(KEY_SPACE); var c := m.fight.clock; await get_tree().create_timer(0.3).timeout; ok("Space stops the battle", m.fight.clock == c); await key(KEY_SPACE); await get_tree().create_timer(0.3).timeout; ok("Space starts it again", m.fight.clock > c)
	var t := []; for i in 200: await get_tree().process_frame; t.append(Performance.get_monitor(Performance.TIME_PROCESS))
	print("FRONT fps %d" % Engine.get_frames_per_second())
	await key(KEY_N)
