extends Node
## What each attack came to and what the hive did with it.  --test=tries [--learns=0] --secs=250
var m: Front
var seen := {}
var moved := 0
var next := 50.0
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
func _process(_d: float) -> void:
	var f := m.fight; var h := f.hive
	for e: Overmind.Try in h.tries:
		if seen.has(e): continue
		seen[e] = true; print("TRY ", JSON.stringify({"t": snappedf(e.t, 1), "b": e.branch, "x": roundi(e.x), "k": Garrison.sec_of(e.x) + 1, "sent": e.sent, "in": e.got, "near": e.near, "fell": int(e.fell), "worth": snappedf(e.worth, 0.01), "began": snappedf(e.till + 1.0, 1)}))
	while moved < h.weighed.size(): print("MOVED ", JSON.stringify(h.weighed[moved])); moved += 1
	if f.clock > next: next += 50.0; print("STATE ", int(f.clock), " held ", "".join(Array(f.men.held).map(func(x): return str(x))), " dead ", f.men.lost_men, " killed ", f.horde.killed())
	if f.clock > float(m.arg("secs", "250")): print("RUSHED ", JSON.stringify(h.rushed.map(func(e: Array) -> Array: return [snappedf(e[0], 1), e[1], int(e[2].z), roundi(e[2].x)]))); get_tree().quit()
