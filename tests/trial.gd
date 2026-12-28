extends Node
## The test field by itself.  --las=x,z --led=0/1 --secs=n --shots=t1,t2 --kill=s: the Warriors die then --tag=
var m: Trial; var shots: Array; var cut := -1.0; var next := 0.0; var tag := ""; var curve := []
func _ready() -> void:
	m = get_parent(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); shots = Array(m.arg("shots", "").split(",", false)).map(func(s: String) -> float: return float(s)); cut = float(m.arg("kill", "-1")); tag = m.arg("tag", "t"); m.show_.ui.visible = m.arg("ui", "") != ""
	if m.arg("cam", "") != "": var c := m.arg("cam", "").split(","); m.cam.focus = Vector3(float(c[0]), 0, float(c[1])); m.cam.dist = float(c[2]); m.cam.turn = float(c[3]) if c.size() > 3 else 0.0
func _process(_d: float) -> void:
	if shots and m.clock >= shots[0]: get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%d.jpg" % [tag, int(shots.pop_front())], 0.85)
	if cut >= 0.0 and m.clock >= cut: cut = -1.0; for b in m.bodies: if b.kind < 3: b.alive = false; b.fall = 0.0
	if m.clock >= next: if m.talk: print("AT %d " % m.clock, m.bodies.map(func(b: Trial.Body) -> String: return "%d:(%d,%d) v%.1f g%d %s" % [b.kind, b.pos.x, b.pos.y, b.speed, b.goal, b.waits]))
	if m.clock >= next: next += 20.0; curve.append([m.watch.alive(), m.horde.killed(), m.horde.alive()])
	if (m.ended >= 0.0 and m.clock > m.ended + 1.0) or m.clock > float(m.arg("secs", "360")):
		print("TRIAL ", JSON.stringify({"tag": tag, "las": m.las_at, "led": m.led, "seed": m.round_, "fell": snappedf(m.ended, 1), "men": m.watch.alive(), "bugs": m.horde.killed(), "las_shots": m.watch.las_shots, "las_hits": m.watch.las_hits, "first": m.watch.fallen.slice(0, 1), "kills": m.kills, "curve": curve,
			"plans": m.mind.log, "bodies": m.bodies.map(func(b: Trial.Body) -> Array: return [b.kind, b.alive, snappedf(b.died, 1), roundi(b.hp), b.hits, b.trod])})); get_tree().quit()
