extends Node
## The bugs themselves, not the spots they are sent to: every led bug that stands or shuffles 20-110 m from the held trench while no rush is on.
## How many riflemen and machine guns could hit it where it is? And why is it there?   --upto=100
var data := PackedByteArray()
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var l := m.land; var h := f.horde; var all := []; var sums := {}; var n := 0; var bad := 0; var tab := {}; var view := {}; var mapped := {}; var wooded := 0
	var at := 20.0
	while at < float(m.arg("upto", "100")):
		while f.clock < at: await get_tree().process_frame
		at += 8.0; f.paused = true; data = PackedByteArray()
		RenderingServer.call_on_render_thread(func() -> void: data = h._rd.buffer_get_data(h._buf[0]))
		while data.is_empty(): await get_tree().process_frame
		var d := data.to_float32_array(); var eyes: Array[Vector3] = []
		for i in Garrison.MAX: if f.men.state[i] == Garrison.POST: eyes.append(f.men.pos[i] + Vector3(0, 1.35, -0.6))
		for i in range(0, h.n, 5):
			var k := i * 16; var q := int(d[k + 12])
			if d[k + 3] != 1.0 or q < 0: continue
			var v0 := Vector2(d[k + 4], d[k + 6]).length(); var going: bool = f.leaders[q].rush > 0.0; var key := ("rush on,  " if going else "no rush, ") + ("standing (under 1.5 m/s)" if v0 < 1.5 else "slow (under 4 m/s)" if v0 < 4.0 else "running")
			var x := d[k]; var z := d[k + 2]; var off := f.hold_z(x) - z
			if off < 20.0 or off > 110.0: continue
			var b := Vector3(x, d[k + 1] + 0.9, z); var c := 0; var g := 0
			for e in eyes: if Vector2(e.x - x, e.z - z).length() < 62.0 and l.sees(e, b): c += 1
			for u in m.plan.guns.size():
				var v := b - m.plan.guns[u].pos; if f.men.crewed[u] and Vector2(v.x, v.z).length() < Defence.REACH and absf(atan2(v.x, -v.z) - m.plan.guns[u].yaw) < Defence.ARC and l.sees(m.plan.guns[u].pos, b): g += 1
			if not tab.has(key): tab[key] = [0, 0, 0]
			tab[key][0] += 1; tab[key][1] += int(c + g > 0); tab[key][2] += c
			if going or v0 > 1.5: continue
			var watch := 0; for e in eyes: if Vector2(e.x - x, e.z - z).length() < 110.0 and l.sees(e, b): watch += 1
			var cc := l.cell_of(Vector2(x, z)); var bits: int = h.vis[cc.y * Field.GW + cc.x]
			var g0 := "in view of 0" if watch == 0 else "in view of 1-8" if watch < 9 else "in view of 9+"
			var g1 := " | map: " + ("hidden" if bits == 0 else ("men see it" if bits & 0x40000000 else "") + (" guns see it" if bits & 0x3fffffff else "") + (" edge" if bits & 0x80000000 else ""))
			view[g0] = view.get(g0, 0) + 1; if watch > 8: g1 += " | %s m out" % ["20-62" if off < 62.0 else "62-100" if off <= 100.0 else "100+"]; mapped[g1] = mapped.get(g1, 0) + 1
			wooded += int(l.in_wood(x, z))
			n += 1; all.append(c); var cell := l.cell_of(Vector2(x, z)); var vis: int = h.vis[cell.y * Field.GW + cell.x]
			if c + g > 0:
				bad += 1; var why := ("ground marked hidden" if vis == 0 else "ground marked seen") + (", standing on others" if d[k + 1] - l.ground(x, z) > 0.5 else "") + (", within 4 m of cover" if vis != 0 and _by(h, cell) else "")
				sums[why] = sums.get(why, 0) + 1
		f.paused = false
	all.sort(); print("FIGHT standing land %d: %d bugs looked at, %.0f%% can be shot where they stand; riflemen on them: median %d, worst tenth %d+" % [Front.number, n, 100.0 * bad / maxi(n, 1), all[n / 2], all[n * 9 / 10]])
	print("FIGHT    standing bugs by how many men see them, near or far: %s | in a wood %.0f%%" % [view.keys().map(func(v): return "%s: %.0f%%" % [v, 100.0 * view[v] / n]), 100.0 * wooded / n])
	for w in mapped: print("FIGHT      in full view: %.0f%%%s" % [100.0 * mapped[w] / n, w])
	for w in sums: print("FIGHT    %4.0f%% of those: %s" % [100.0 * sums[w] / bad, w])
	for w in tab: print("FIGHT    %s: %d bugs, %.0f%% can be shot, by %.1f riflemen each" % [w, tab[w][0], 100.0 * tab[w][1] / tab[w][0], float(tab[w][2]) / maxi(tab[w][1], 1)])
	get_tree().quit()
func _by(h: Horde, c: Vector2i) -> bool:
	for b in range(-2, 3): for a in range(-2, 3): if h.vis[(c.y + b) * Field.GW + c.x + a] == 0: return true
	return false
