extends Node
## Map from above of the led side: black = hidden from the guns, grey = seen, green = led bugs hidden, red = led bugs in sight, white = died here since the last map.  --at=s
func _ready() -> void:
	var m: Lab = get_parent(); m.fixed = 1.0 / 60.0; m.rate = 6.0; var s := m.led_side
	while m.clock < float(m.arg("at", "40")): await get_tree().process_frame
	var box := []
	RenderingServer.call_on_render_thread(func() -> void: box.append(m.swarm._rd.buffer_get_data(m.swarm._buf[0]).to_float32_array()))
	while box.is_empty(): await get_tree().process_frame
	var a: PackedFloat32Array = box[0]; const K := 7; var im := Image.create(152 * K, 130 * K, false, Image.FORMAT_RGB8); var x0: float = LabField.CX[s] - 76.0
	for z in range(-126, 4, 2): for u in range(0, 152, 2):
		var c := m.field.cell_of(Vector2(x0 + u + 1, z + 1)); im.fill_rect(Rect2i(u * K, (z + 126) * K, 2 * K, 2 * K), Color.from_hsv(0, 0, 0.12 * m._bits(m.swarm.vis[c.y * Field.GW + c.x]) + (0.1 if m.swarm.vis[c.y * Field.GW + c.x] else 0.0)))
	for i in m.swarm.n:
		var o := i * 16
		if int(a[o + 9]) != s or a[o + 3] == 0.0 or a[o + 2] < -125.0 or a[o + 2] > 3.0: continue
		var c := m.field.cell_of(Vector2(a[o], a[o + 2])); var col := Color.WHITE if a[o + 3] > 1.5 else (Color.RED if m.swarm.vis[c.y * Field.GW + c.x] else Color.GREEN)
		im.fill_rect(Rect2i(int((a[o] - x0) * K) - 1, int((a[o + 2] + 126) * K) - 1, 3, 3), col)
	print("MAP saved ", im.save_jpg("res://_scratch/map.jpg", 0.9), " at ", m.clock); get_tree().quit()
