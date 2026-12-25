extends Node
## Woods in front of the first trench, sector by sector, against how that sector does.  --secs=160, 0 = only the land
## wood = share of the ground 0-110 m ahead of the front trench that is still trees; near = m from the trench to the closest of them; hidden = share of that ground no gun and no man can see into
var m: Front
var secs := 160.0
var next := 5.0
var looks := 0
var inw := PackedFloat32Array()
var all := PackedFloat32Array()
var start := PackedInt32Array()
func _ready() -> void:
	m = get_parent(); secs = float(m.arg("secs", "160")); inw.resize(12); all.resize(12)
	if m.arg("shots", "") == "": m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var f := m.fight; var h := f.horde
	if start.is_empty() and f.clock >= 3.0: start = h.vis.duplicate()
	if f.clock >= next and f.clock < secs:
		next += 2.0; looks += 1
		for j in Horde.CH: for i in Horde.CW:
			var x := i * 8.0 - 446.0; var z := j * 8.0 - 496.0
			if absf(x) > 439.0: continue
			var d := m.plan.near_line(Vector2(x, z), 0)
			if d < -110.0 or d > -6.0: continue
			var k := Garrison.sec_of(x); var n: int = h.coarse[Horde.CW * Horde.CH + j * Horde.CW + i]; all[k] += n; if m.land.in_wood(x, z): inw[k] += n
	if f.clock < secs or f.clock < 3.0: return
	set_process(false)
	for k in 12:
		var w := 0; var c := 0; var near := 999.0; var hid := 0
		for j in Land.ROWS: for i in Field.GW:
			var x := i * 2.0 - 449.0; var z := j * 2.0 - 499.0
			if absf(x) > 439.0 or Garrison.sec_of(x) != k: continue
			var d := -m.plan.near_line(Vector2(x, z), 0)
			if d < 0.0 or d > 110.0: continue
			c += 1; hid += int(start[j * Field.GW + i] == 0)
			if m.land.wood[j * Field.GW + i] == 1: w += 1; near = minf(near, d)
		var falls := f.men.log.filter(func(e): return e[1] == "back" and e[2] == k); var first: float = falls[0][0] if falls.size() else -1.0
		print("WOODS land %d sector %2d wood %3.0f%% near %4.0f hidden %3.0f%% first fall %4.0f falls %d | bugs ahead %4.0f in woods %4.0f" % [Front.number, k + 1, 100.0 * w / c, near, 100.0 * hid / c, first, falls.size(), all[k] / maxi(looks, 1), inw[k] / maxi(looks, 1)])
	var far := 0; var rear := 0; var all_rear := 0     # woods further out, which the swarm can still use; and trees left standing between the trenches
	for j in Land.ROWS: for i in Field.GW:
		var p := Vector2(i * 2.0 - 449.0, j * 2.0 - 499.0); if absf(p.x) > 439.0: continue
		var d := m.plan.near_line(p, 0); var w := int(m.land.wood[j * Field.GW + i])
		if d < -110.0 and d > -190.0: far += w
		if d > 0.0 and m.plan.near_line(p, Defence.LINES - 1) < 0.0: all_rear += 1; rear += w
	print("WOODS land %d far %d m2, between the trenches %.0f%%, stumps %d trees %d, share covered %.0f%%" % [Front.number, far * 4, 100.0 * rear / all_rear, m.plan.stumps.size(), m.land.trees.size(), 100.0 * m.plan.share(1)])
	get_tree().quit()
