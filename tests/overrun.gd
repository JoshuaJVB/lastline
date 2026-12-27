extends Node
## How much of the front gets overrun, and where.  --test=overrun --secs=330
## Every 30 s: the line each of the 12 sectors still holds (0 = the front trench), men lost, bugs killed, and bugs within 255 m of the trench in each quarter of the front.
var m: Front
var next := 30.0
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
func _process(_d: float) -> void:
	var f := m.fight
	if f.clock < next: return
	next += 30.0; var near := [0, 0, 0, 0]
	for i in range(2, Horde.CW - 2):
		var x := i * 8.0 - 446.0; var z := f.hold_z(x)
		for j in range(maxi(int((z - 255.0 + 500.0) / 8.0), 0), int((z + 500.0) / 8.0) + 1): near[clampi(int((x + 440.0) / 220.0), 0, 3)] += f.horde.coarse[Horde.CW * Horde.CH + j * Horde.CW + i]
	print("OVERRUN %d s: held %s, men lost %d, killed %d, alive %d, near %s" % [f.clock, "".join(Array(f.men.held).map(func(x): return str(x))), f.men.lost_men, f.horde.killed(), f.horde.alive(), near])
	if f.clock > float(m.arg("secs", "330")): print("OVERRUN falls ", JSON.stringify(f.men.log.map(func(e: Array) -> Array: return [snappedf(e[0], 1), e[1], e[2] + 1, e[3]]))); get_tree().quit()
