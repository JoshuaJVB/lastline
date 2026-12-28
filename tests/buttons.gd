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
func _shot(nm: String) -> void: get_viewport().get_texture().get_image().save_jpg("res://_scratch/btn_%s.jpg" % nm, 0.85)
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	if get_tree().root.has_node("Clicker"): return      # the front comes back with the same command line
	var me: Node = get_script().new(); me.name = "Clicker"; get_tree().root.add_child.call_deferred(me); me.go.call_deferred()
func go() -> void:
	await _wait(3.0); _shot("front"); await _click("Test field"); await _wait(6.0); _shot("trial"); print("AT ", get_tree().current_scene.name, " ", Trial.las_at)
	await _click("Far back"); await _wait(5.0); print("AT ", get_tree().current_scene.name, " ", Trial.las_at); await _click("Tell me what"); await _wait(12.0); _shot("told"); await _click("By nobody"); await _wait(3.0); print("LED ", Trial.led)
	await _click("Back to the front"); await _wait(6.0); print("AT ", get_tree().current_scene.name)
	await _click("New ground"); await _wait(12.0); _shot("scarp"); print("AT ", get_tree().current_scene.name, " bugs ", get_tree().current_scene.horde.alive()); await _click("The spur"); await _wait(2.0); _shot("spur"); await _click("Back to the front"); await _wait(6.0); print("AT ", get_tree().current_scene.name); get_tree().quit()
