extends "res://tests/posts.gd"
## Ground, woods and tents: from the game's height, at the edge of a wood, inside it, the camp, an aid post.  --test=scene --as=x -> _scratch/post_<as>_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var pl := f.plan; var land := m.land; while f.clock < float(m.arg("at", "3")): await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.1; cam.far = 2500; add_child(cam); cam.make_current(); var n: String = m.arg("as", "x"); var at := func(p: Vector2, u: float) -> Vector3: return Vector3(p.x, land.ground(p.x, p.y) + u, p.y)
	print("SCENE %d trees, %d stumps, %d tents of %d camps, %d aid posts" % [land.trees.size(), pl.stumps.size(), pl.camp.size() / 10 * 2 + pl.dumps.size() * 3, pl.camp.size() / 10, pl.aid.size()])
	var best := -1; var most := -1.0      # the edge of the wood nearest the middle of the front line
	for i in land.trees.size(): var t := land.trees[i]; var d := -absf(t.x) - absf(t.z - pl.z_at(1, clampf(t.x, -430, 430))) * 0.5; if best < 0 or d > most: most = d; best = i
	var t := Vector2(land.trees[best].x, land.trees[best].z); var e := Vector3(16, 0, 24); e.y = maxf(land.ground(t.x + e.x, t.y + e.z) + 5.0 - land.ground(t.x, t.y) - 3.5, -1.0); await shot(n + "_edge", at.call(t, 3.5), e); for w in f.hive.beasts: if w.slot == 0 and w.brood < 6 and w.brood % 2 == 0: await shot(n + "_lead%d" % w.brood, at.call(w.pos, 1.5), Basis(Vector3.UP, w.yaw + 0.6) * Vector3(0, 4.5, -10)); await shot(n + "_wood", at.call(t, 40.0 * 0.0 + 2.0), Vector3(-34, 34, 60))
	var thick := t; var much := -1      # where the trees stand closest
	for i in range(0, land.trees.size(), 9): var p := Vector2(land.trees[i].x, land.trees[i].z); var k := 0; for o in land.trees: k += int(absf(o.x - p.x) < 16.0 and absf(o.z - p.y) < 16.0); if k > much: much = k; thick = p
	var low := func(v: Vector3) -> Vector3: v.y += land.ground(thick.x + v.x, thick.y + v.z) - land.ground(thick.x, thick.y); return v
	await shot(n + "_dense", at.call(thick, 2.0), low.call(Vector3(9, 2.2, 13))); await shot(n + "_above", at.call(thick, 0.0), Vector3(-30, 45, 60))
	var z := pl.z_at(0, 40.0); await shot(n + "_nomans", at.call(Vector2(40, z - 30), 0.0), Vector3(4, 3.2, 14)); await shot(n + "_high", at.call(Vector2(0, z - 20), 0.0), Vector3(0, 70, 85)); await shot(n + "_wide", at.call(Vector2(0, z), 0.0), Vector3(0, 240, 300))
	var hole := Vector2(0, z - 60); var near_ := 1e9
	for j in range(int(z) - 160, int(z) - 40): for i in range(-200, 200): if land.mask[(j + 500) * Field.W + i + 450] < -1.05: var d := Vector2(i, j).distance_to(Vector2(0, z - 60)); if d < near_: near_ = d; hole = Vector2(i, j)
	await shot(n + "_hole", at.call(hole, 0.0), Vector3(4, 7, 8))
	var c := pl.camp[2]; await shot(n + "_camp", at.call(Vector2(c.x, c.z + 5), 0.8), Vector3(9, 5, 13)); var y = pl.bays.filter(func(b): return b.kind == "aid")[2]; await shot(n + "_aid", at.call(y.mid, 1.5), Vector3(5, 6, 9))
	get_tree().quit()
