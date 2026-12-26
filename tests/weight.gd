extends Node
## Where the flood is thick, and what becomes of it.  --test=weight [--weight=0] [--hold=0] [--thin=0.25] --secs=330
## Every 5 s, for the ground of each of the four branches: bugs from the held trench to 255 m out, how many of them a gun can hit, bugs at the trench, men.
var m: Front
var next := 20.0
var rows: Array = []
var said := 0
func _ready() -> void:
	m = get_parent()
	if m.arg("test", "") == "weight": m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
func _process(_d: float) -> void:
	var f := m.fight; var h := f.hive
	while said < h.rushed.size(): var e: Array = h.rushed[said]; said += 1; print("WEIGHTR %d s branch %d%s: %s at %d" % [e[0], e[1], " (heavy)" if e[1] == h.heavy else "", ["as it stands", "storm", "past", "pin and charge", "", "STRIKE", "", "small"][int(e[2].z)], e[2].x])
	if f.clock < next: return
	next += 5.0; var all := [0, 0, 0, 0]; var open := [0, 0, 0, 0]; var at := [0, 0, 0, 0]; var men := [0, 0, 0, 0]
	for i in range(2, Horde.CW - 2):
		var x := i * 8.0 - 446.0; var r := clampi(int((x + 440.0) / 220.0), 0, 3); var z := f.hold_z(x)
		for j in range(maxi(int((z - 255.0 + 500.0) / 8.0), 0), int((z + 500.0) / 8.0) + 1):
			var c := j * Horde.CW + i; var v: int = f.horde.coarse[Horde.CW * Horde.CH + c]; all[r] += v; open[r] += f.horde.coarse[c]; if z - (j * 8.0 - 496.0) < 24.0: at[r] += v
	for k in Garrison.SECS: men[k / 3] += f.men.men_of(mini(f.men.held[k], Garrison.LAST), k).size()
	var w := f.horde.why(); rows.append([snappedf(f.clock, 1), h.heavy, h.weight_x, all, open, at, men, w[2] + w[6], f.horde.killed(), "".join(Array(f.men.held).map(func(x): return str(x))), f.men.lost_men, f.horde.alive()])
	print("WEIGHT ", JSON.stringify(rows[-1]))
	if f.clock > float(m.arg("secs", "330")):
		print("WEIGHT moved ", JSON.stringify(h.weighed)); print("WEIGHT rushes ", JSON.stringify(h.rushed.map(func(e: Array) -> Array: return [snappedf(e[0], 1), e[1], e[2].z, snappedf(e[2].x, 1)]))); print("WEIGHT falls ", JSON.stringify(f.men.log.map(func(e: Array) -> Array: return [snappedf(e[0], 1), e[1], e[2] + 1, e[3]]))); print("WEIGHT real ", Time.get_ticks_msec() / 1000); get_tree().quit()
