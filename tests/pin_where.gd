extends Node
## Where the termagants of a branch are during its rush: alive, how far from the trench, standing, and how many of them can see a man in the stretch.  --upto=170
var m: Front
var next := 0.0
var got := {}
var data := PackedFloat32Array()
var sums := {}
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var f := m.fight; var h := f.hive; if f.clock > float(m.arg("upto", "170")): _end(); return
	for n in h.rushed.size():
		var e: Array = h.rushed[n]; var t := int((f.clock - e[0]) / 4.0) * 4; if e[2].z != 3.0 or t > 52 or got.has([n, t]): continue
		got[[n, t]] = true; RenderingServer.call_on_render_thread(func() -> void: data = f.horde._rd.buffer_get_data(f.horde._buf[0]).to_float32_array(); _say.call_deferred(n, t, e)); return
func _say(n: int, t: int, e: Array) -> void:
	var f := m.fight; var a: Vector4 = e[2]; var bins := [0, 0, 0, 0, 0, 0]; var st := 0; var see := 0; var claw := [0, 0, 0, 0, 0, 0]; var led := 0; var q: int = f.hive.branches[e[1]].lead; var marks := []; var looked := 0; var any_ := 0; var bit := 0
	for i in Garrison.MAX: if f.men.state[i] == Garrison.POST and f.men.posts[f.men.post[i]].line == f.men.held[m.fight.men.sec_of(f.men.pos[i].x)] and absf(f.men.pos[i].x - a.x) < a.w: marks.append(f.men.pos[i])
	for k in range(0, data.size(), 16):
		if data[k + 3] != 1.0 or absf(data[k] - a.x) > 60.0: continue
		var gant := data[k + 9] > 0.5; var off := f.hold_z(data[k]) - data[k + 2]; if off < 0.0 or off > 300.0: continue
		var b := 0 if off < 32 else 1 if off < 52 else 2 if off < 76 else 3 if off < 110 else 4 if off < 180 else 5; if not gant: claw[b] += 1; continue
		bins[b] += 1; led += int(int(data[k + 12]) == q)
		if off < 76.0 and Vector2(data[k + 4], data[k + 6]).length() < 1.0:
			st += 1; if looked < 60 and marks.size() > 0:
				looked += 1; var p := Vector3(data[k], data[k + 1] + 1.1, data[k + 2]); var j: Vector3 = marks[looked * 7 % marks.size()]; see += int(_clear(p, j + Vector3(0, 1.3, 0))); any_ += int(marks.any(func(w: Vector3) -> bool: return _clear(p, w + Vector3(0, 1.3, 0)))); var ck := f.land.cell_of(Vector2(p.x, p.z)); bit += int((f.horde.vis[ck.y * Field.GW + ck.x] >> 30) & 1)
	var s: Array = sums.get_or_add(t, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]); s[0] += 1
	for b in 6: s[1 + b] += bins[b]
	s[7] += led; s[8] += st; s[9] += looked; s[10] += see; s[11] += _heat(a); s[14] += any_; s[15] += bit; s[12] += claw[0] + claw[1] + claw[2]; s[13] += claw[3] + claw[4]
func _heat(a: Vector4) -> float: var g := m.fight.men; var k := g.held[m.fight.men.sec_of(a.x)] * 113 + int((a.x + 450.0) / 8.0); return g.heat[k] if k < g.heat.size() else -1.0

func _end() -> void:
	var ts := sums.keys(); ts.sort()
	for t in ts: var s: Array = sums[t]; var n := float(s[0]); print("WHERE +%2d s, %2d rushes | termagants <32 %d <52 %d <76 %d <110 %d <180 %d <300 %d, led by it %d | standing %d, see a given man %d%%, any man there %d%%, men see it %d%% | heat %.1f | others <76 %d, to 180 %d" % [t, n, s[1] / n, s[2] / n, s[3] / n, s[4] / n, s[5] / n, s[6] / n, s[7] / n, s[8] / n, 100.0 * s[10] / maxf(s[9], 1), 100.0 * s[14] / maxf(s[9], 1), 100.0 * s[15] / maxf(s[9], 1), s[11] / n, s[12] / n, s[13] / n])
	get_tree().quit()
## As the shader has it: over the edge right in front of the man.
func _clear(e: Vector3, t: Vector3) -> bool:
	var l := Vector2(e.x - t.x, e.z - t.z).length(); if l > 82.0: return false
	var n := int(l / 1.5) + 1
	for k in range(1, n): var q := e.lerp(t, float(k) / n); if Vector2(q.x - t.x, q.z - t.z).length() > 5.0 and m.land.ground(q.x, q.z) > q.y: return false
	return true
