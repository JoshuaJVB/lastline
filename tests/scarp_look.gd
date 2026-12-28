extends Node
## Pictures of the cliff wall. --cams=x,z,dist,turn;...  --times=s,s  --tag=
var m: Scarp; var cams: Array; var times: Array; var tag := ""; var k := 0; var wait := 8
func _ready() -> void: m = get_parent(); cams = Array(m.arg("cams", "40,-110,420,3.14").split(";")); times = Array(m.arg("times", "0").split(",")).map(func(s: String) -> float: return float(s)); tag = m.arg("tag", "look"); process_priority = 100
func _process(_d: float) -> void:
	if times.is_empty(): get_tree().quit(); return
	if m.clock < times[0]: return
	if k >= cams.size(): k = 0; times.pop_front(); return
	var c: PackedStringArray = cams[k].split(","); m.cam.focus = Vector3(float(c[0]), m.land.ground(float(c[0]), float(c[1])), float(c[1])); m.cam.dist = float(c[2]); m.cam.turn = float(c[3]); m.cam._place(1.0); wait -= 1
	if wait == 0: get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%d_%d.jpg" % [tag, int(times[0]), k], 0.85); wait = 8; k += 1
