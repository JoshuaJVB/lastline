extends Node
## Follows every bug of one synapse creature after it is killed by a real click: linked -> shock -> feral -> relinked.
## --stage=assemble|charge  --wait=s into that stage  --alone=1 kills only the one creature (default: the whole attack)
var m: Node
var data := PackedFloat32Array()

func read() -> PackedFloat32Array:
	data = PackedFloat32Array()
	RenderingServer.call_on_render_thread(func() -> void: data = m.tide._rd.buffer_get_data(m.tide._buf[0]).to_float32_array())
	while data.is_empty(): await get_tree().process_frame
	return data

func click(s: Hive.Synapse) -> void:
	m.cam.focus = Vector3(s.pos.x, 0, s.pos.y); m.cam._place(1.0)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = m.marks.at(s); e.global_position = e.position; Input.parse_input_event(e)
	await get_tree().process_frame

func _ready() -> void:
	m = get_parent(); m.rate = 4.0; var h: Hive = m.hive; var st: int = Hive.ASSEMBLE if m.arg("stage", "assemble") == "assemble" else Hive.CHARGE
	while h.pack.is_empty() or h.pack[0].state != st or h.since < float(m.arg("wait", "10")): await get_tree().process_frame
	m.rate = 1.0; var them: Array = h.pack.duplicate(); var one: Hive.Synapse = them[1]
	if m.arg("alone", "0") == "1": them = [one]
	for s: Hive.Synapse in them:              # the others first, as many shells as it takes
		while s != one and s.alive:
			await click(s); var c0: float = m.war.clock
			while m.war.clock < c0 + 1.5: await get_tree().process_frame
	while one.hp > 5.0:
		await click(one); var c1: float = m.war.clock
		while m.war.clock < c1 + 1.5: await get_tree().process_frame
	await click(one)
	var a := await read(); var ids: PackedInt32Array = []
	for i in m.tide.n: if a[i * 16 + 3] == 1.0 and int(a[i * 16 + 12]) == one.slot: ids.append(i)
	var w0: float = m.war.clock
	while one.alive:
		await get_tree().process_frame
		if m.war.clock > w0 + 2.0: w0 = m.war.clock; await click(one)
	var t0: float = m.war.clock
	print("BREAK %s of %d bugs, stage %s" % [Hive.KINDS[one.kind][0], ids.size(), m.arg("stage", "assemble")])
	var gone := {}                          # a dead bug's place is reused by a new one
	for t: float in [0.4, 1.5, 3.0, 4.5, 6.0, 9.0, 14.0, 22.0, 35.0]:
		if t > 14.0: m.rate = 4.0
		while m.war.clock < t0 + t: await get_tree().process_frame
		a = await read(); var c := [0, 0, 0, 0]; var sp := 0.0; var south := 0.0; var feral := 0; var xs: Array[float] = []; var stuck := 0
		for i in ids:
			var o := i * 16
			if a[o + 3] != 1.0: gone[i] = true
			if gone.has(i): c[3] += 1; continue
			var v := Vector2(a[o + 4], a[o + 6]); sp += v.length(); xs.append(a[o])
			if a[o + 12] >= 0.0: c[0] += 1
			elif a[o + 13] > 0.0: c[1] += 1
			else:
				c[2] += 1; feral += 1; south += v.normalized().dot(Vector2(a[o + 14], a[o + 15]))
				if v.length() < 0.5: stuck += 1
		xs.sort(); var live := maxi(ids.size() - c[3], 1)
		print("BREAK t=%5.1f linked=%d shock=%d feral=%d dead=%d speed=%.1f m/s feral_along_heading=%.2f feral_stuck=%d width(10-90%%)=%.0f m" % [m.war.clock - t0, c[0], c[1], c[2], c[3], sp / live, south / maxi(feral, 1), stuck, (xs[int(xs.size() * 0.9)] - xs[int(xs.size() * 0.1)]) if xs.size() > 10 else 0.0])
	get_tree().quit()
