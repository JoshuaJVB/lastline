extends Node
## One row a second: how many bugs are led / in shock / feral, men and sectors left, attacks.
## --snipe=assemble|charge --wait=s  clicks (real mouse events) on every creature of an attack, s seconds into that stage.
## --secs=n (battle seconds)  --speed=n  --csv=path  --shots=t1,t2 (screens)
var m: Node
var f: FileAccess
var next := 0.0
var snipe := ""
var clicked := 0.0
var shots: Array = []

func _ready() -> void:
	m = get_parent(); snipe = m.arg("snipe", ""); m.rate = float(m.arg("speed", "1"))
	for s: String in m.arg("shots", "").split(",", false): shots.append(float(s))
	f = FileAccess.open("res://_scratch/%s.csv" % m.arg("csv", "hive"), FileAccess.WRITE)
	f.store_line("t,alive,led,shock,feral,killed,leaked,men1,men2,men3,held1,held2,held3,synapse,target")

func _process(_d: float) -> void:
	var w: War = m.war; var t: Tide = m.tide; var h: Hive = m.hive
	if w.clock >= next:
		next += 1.0; var n := 0
		for s in h.brood: n += int(s.alive)
		f.store_line(",".join([w.clock, t.alive, t.linked, t.shocked, t.feral, t.killed, t.leaked, w.line_men(0), w.line_men(1), w.line_men(2), w.line_held(0), w.line_held(1), w.line_held(2), n, h.target].map(func(v): return str(v))))
	if snipe != "" and not h.pack.is_empty() and w.clock > clicked + 1.5 and h.since > float(m.arg("wait", "6")) and h.pack[0].state == (Hive.ASSEMBLE if snipe == "assemble" else Hive.CHARGE):
		clicked = w.clock; var s: Hive.Synapse = h.pack[0]
		m.cam.focus = Vector3(s.pos.x, 0, s.pos.y); m.cam._place(1.0)
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = m.marks.at(s); e.global_position = e.position; Input.parse_input_event(e)
	if not shots.is_empty() and w.clock >= shots[0]:
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%d.jpg" % [m.arg("csv", "hive"), int(shots.pop_front())], 0.85)
	if w.clock > float(m.arg("secs", "120")):
		for a in h.history: print("ATTACK ", a)
		print("END t=%d men %d/%d/%d held %d/%d/%d killed %d leaked %d synapse killed %d" % [w.clock, w.line_men(0), w.line_men(1), w.line_men(2), w.line_held(0), w.line_held(1), w.line_held(2), t.killed, t.leaked, h.killed])
		print("\n".join(w.log_lines)); get_tree().quit()
