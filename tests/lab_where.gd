extends Node
## Where bugs die and how many stand in sight of a gun, per 15 m band from the trench.  --led=left|right --from=s --secs=s
var m: Lab
func read(i: int) -> PackedFloat32Array:
	var box := []
	RenderingServer.call_on_render_thread(func() -> void: box.append(m.swarm._rd.buffer_get_data(m.swarm._buf[i]).to_float32_array()))
	while box.is_empty(): await get_tree().process_frame
	return box[0]
func _ready() -> void:
	m = get_parent(); m.fixed = 1.0 / 60.0; m.rate = 6.0
	var dead := [{}, {}]; var stand := [{}, {}]; var open := [{}, {}]; var seen_dead := {}; var spots := {}; var from := float(m.arg("from", "20"))
	while m.clock < from: await get_tree().process_frame
	while m.clock < float(m.arg("secs", "60")):
		var t := m.clock + 1.0
		while m.clock < t: await get_tree().process_frame
		var a: PackedFloat32Array = await read(0)
		for i in m.swarm.n:
			var o := i * 16; var st := a[o + 3]; var s := int(a[o + 9]); var b := int(-a[o + 2] / 15.0)
			if st == 1.0:
				seen_dead.erase(i); stand[s][b] = stand[s].get(b, 0) + 1
				var c := m.field.cell_of(Vector2(a[o], a[o + 2])); if m.swarm.vis[c.y * Field.GW + c.x] != 0: open[s][b] = open[s].get(b, 0) + 1
			elif st == 3.0 and not seen_dead.has(i):
				seen_dead[i] = true; dead[s][b] = dead[s].get(b, 0) + 1
				if s == m.led_side: var q := Vector2i(int((a[o] - LabField.CX[s] + 80.0) / 10.0), b * 15); spots[q] = spots.get(q, 0) + 1
	var secs := float(m.arg("secs", "60")) - from
	for b in range(0, 13): print("WHERE %3d-%3d m   LEFT standing %5.0f  in sight %3.0f%%  dead/s %5.1f    RIGHT standing %5.0f  in sight %3.0f%%  dead/s %5.1f" % [b * 15, b * 15 + 15,
		stand[0].get(b, 0) / secs, 100.0 * open[0].get(b, 0) / maxf(stand[0].get(b, 0), 1), dead[0].get(b, 0) / secs, stand[1].get(b, 0) / secs, 100.0 * open[1].get(b, 0) / maxf(stand[1].get(b, 0), 1), dead[1].get(b, 0) / secs])
	var ks := spots.keys(); ks.sort_custom(func(p, q): return spots[p] > spots[q])
	for k in ks.slice(0, 14): print("SPOT u=%d..%d  %d m out: %.1f deaths/s" % [k.x * 10 - 80, k.x * 10 - 70, k.y, spots[k] / secs])
	var hid := 0; var all := 0
	for z in range(-62, -20, 2): for u in range(-70, 71, 2): var c := m.field.cell_of(Vector2(LabField.CX[0] + u, z)); all += 1; hid += int(m.swarm.vis[c.y * Field.GW + c.x] == 0)
	print("COVER 20-62 m: %d of %d cells hidden, %d m2" % [hid, all, hid * 4]); get_tree().quit()
