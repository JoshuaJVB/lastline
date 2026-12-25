extends Node
## Where gunners stand to their guns and riflemen to the wall in front of them, in numbers.
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var g := f.men; while f.clock < 25.0: await get_tree().process_frame
	f.paused = true; var n := 0
	for i in Garrison.MAX:
		if g.state[i] != Garrison.POST or g.post[i] < 0: continue
		var p := g.posts[g.post[i]]; if p.gun < 0: continue
		var e := f.plan.guns[p.gun].pos; var q := Basis(Vector3.UP, g.gun_yaw[p.gun]) * (g.pos[i] - e); n += 1
		if n % 6 == 0: print("WHERE gunner line %d: from the gun, in the gun's own frame right %.2f up %.2f back %.2f | man's yaw %.2f gun %.2f | ground under gun %.2f, under man %.2f (to his feet)" % [p.line, q.x, q.y, q.z, g.yaw[i], -g.gun_yaw[p.gun], m.land.ground(e.x, e.z) - g.pos[i].y, m.land.ground(g.pos[i].x, g.pos[i].z) - g.pos[i].y])
	var rows := {}; n = 0
	for i in Garrison.MAX:
		if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].gun >= 0: continue
		var fw := -Basis(Vector3.UP, g.yaw[i]).z; n += 1
		for d: float in [-0.6, -0.3, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.4, 1.8, 2.4]: rows.get_or_add(d, []).append(m.land.ground(g.pos[i].x + fw.x * d, g.pos[i].z + fw.z * d) - g.pos[i].y)
	for d: float in rows: var r: Array = rows[d]; r.sort(); print("WHERE %d riflemen, ground %.1f m ahead against his feet: tenth %.2f middle %.2f ninth %.2f" % [n, d, r[r.size() / 10], r[r.size() / 2], r[r.size() * 9 / 10]])
	get_tree().quit()
