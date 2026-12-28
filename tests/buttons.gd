extends Node
## Clicks through the screen the way a person does: the front, its button, the test field, a place for the lascannon, back to the front, the cliff wall, one of its views, back again.
func _find(what: String) -> Button:
	for b in get_tree().root.find_children("*", "Button", true, false): if (b as Button).text.contains(what) and b.is_visible_in_tree(): return b
	return null
func _click(what: String) -> bool:
	var b := _find(what); if b == null: print("BUTTON missing: ", what); return false
	var at := b.get_global_rect().get_center()
	for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e, true); await get_tree().process_frame
	print("BUTTON clicked: ", what, " at ", at); return true
## The list at the top right, with the mouse: every box lights up its own trench or strongpoint, and a click goes there.
func _roll() -> void:
	var s: Roll = get_tree().current_scene.strip; var cam: FlyCam = get_tree().current_scene.cam; var good := 0; var went := 0
	for e: Array in s._all:
		var at := s.global_position + (e[0] as Rect2).get_center(); var mv := InputEventMouseMotion.new(); mv.position = at; mv.global_position = at; get_viewport().push_input(mv, true); await get_tree().process_frame; await get_tree().process_frame
		var t: Vector3i = e[1]; var c := s._mark.get_aabb().get_center(); var p: Vector2 = s.b.plan.forts[t.z].c if t.z >= 0 else s.b.plan.stretches[t.y].mid; good += int(s.on == t and s._mark.visible and Vector2(c.x, c.z).distance_to(p) < 40.0)
		for down in [true, false]: var k := InputEventMouseButton.new(); k.button_index = MOUSE_BUTTON_LEFT; k.pressed = down; k.position = at; k.global_position = at; get_viewport().push_input(k, true); await get_tree().process_frame
		went += int(Vector2(cam.focus.x, cam.focus.z).distance_to(p) < 60.0)
	print("ROLL %d boxes: %d light up their own place, %d clicks go there" % [s._all.size(), good, went])
func _shot(nm: String) -> void: get_viewport().get_texture().get_image().save_jpg("res://_scratch/btn_%s.jpg" % nm, 0.85)
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	if get_tree().root.has_node("Clicker"): return      # the front comes back with the same command line
	var me: Node = get_script().new(); me.name = "Clicker"; get_tree().root.add_child.call_deferred(me); me.go.call_deferred()
func go() -> void:
	await _wait(3.0); _shot("front"); await _click("Test field"); await _wait(6.0); _shot("trial"); print("AT ", get_tree().current_scene.name, " ", Trial.las_at)
	await _click("Far back"); await _wait(5.0); print("AT ", get_tree().current_scene.name, " ", Trial.las_at); await _click("Tell me what"); await _wait(12.0); _shot("told"); await _click("By nobody"); await _wait(3.0); print("LED ", Trial.led)
	await _click("Back to the front"); await _wait(6.0); print("AT ", get_tree().current_scene.name)
	await _click("New ground"); await _wait(12.0); _shot("scarp"); print("AT ", get_tree().current_scene.name, " bugs ", get_tree().current_scene.horde.alive()); await _click("The spur"); await _wait(2.0); _shot("spur"); await _click("The canyon"); await _wait(1.0); await _roll(); await _click("Where the fighting"); await _wait(1.0); await _click("Back to the front"); await _wait(6.0); print("AT ", get_tree().current_scene.name); get_tree().quit()
