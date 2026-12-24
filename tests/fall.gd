extends Node
## Marines fall to real blows, the loss is announced, and R brings the squad back.
static var again := false
func ck(n: String, ok: bool, v: Variant) -> void: print("SMOKE %s %s  %s" % ["PASS" if ok else "FAIL", n, v])
func _ready() -> void:
	var m := get_parent(); var s: Squad = m.squad
	await get_tree().create_timer(0.8).timeout
	if again:
		ck("R brings the squad back", s.standing().size() == 4 and s.men[0].health == 100.0 and not m.lost.visible, s.standing().size()); get_tree().quit(); return
	for q in s.men: q.pos = Vector3(-75 + q.id * 2.5, 0, -60); q.path.clear()
	m.centre(); var hunted := 0; var shot := false
	for i in 2400:
		await get_tree().process_frame
		for h in m.tide.hunters: hunted = maxi(hunted, h)
		if not shot and s.men[0].health < 55.0:
			shot = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/fall.jpg", 0.9)
		if s.standing().size() == 2: s.select([0, 1, 2, 3]); ck("fallen can't be selected", s.selected().size() == 2, s.selected().size()); break
	while not s.standing().is_empty(): await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	ck("xenos hunted them", hunted > 20, hunted); ck("loss is announced", m.lost.visible, m.war.clock)
	var c: float = m.war.clock; await get_tree().create_timer(0.3).timeout; ck("the war goes on", m.war.clock > c, m.war.clock)
	again = true; var e := InputEventKey.new(); e.physical_keycode = KEY_R; e.pressed = true; Input.parse_input_event(e)
