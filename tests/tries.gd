extends Node
## What each attack showed: how weak the hive thought the place was, how many bugs got into the trench there, whether it fell.  --test=tries --secs=260
var m: Front
var seen := 0
var open: Array = []
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
func _process(_d: float) -> void:
	var f := m.fight; var h := f.hive; var g := f.men
	while seen < h.rushed.size():
		var e: Array = h.rushed[seen]; seen += 1; var r := h.branches[e[1]]; var x: float = e[2].x if e[2].z > 0.0 else r.place.x; var k := Garrison.sec_of(x)
		open.append({"t": snappedf(e[0], 1), "b": e[1], "kind": int(e[2].z), "x": roundi(x), "k": k, "line": g.held[k], "guess": snappedf(r.least, 0.1), "bugs": r.waiting, "men": g.men_of(mini(g.held[k], 4), k).size(), "end": f.clock + r.long + 6.0, "in": 0, "secs_in": 0.0, "fell": 0})
	for o: Dictionary in open.duplicate():
		var n: int = g.bugs[mini(o.line, 4)][o.k]; o["in"] = maxi(o["in"], n); if n > 5: o.secs_in += f.fixed
		if g.held[o.k] > o.line: o.fell = 1
		if f.clock > o.end: o.erase("end"); o.secs_in = snappedf(o.secs_in, 0.1); print("TRY ", JSON.stringify(o)); open.erase(o)
	if f.clock > float(m.arg("secs", "260")): get_tree().quit()
