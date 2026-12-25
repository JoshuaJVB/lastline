extends Node
## How many men can see each waiting Warrior: at the height of a bug's back, and at his own.
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight
	while f.clock < 34.0: await get_tree().process_frame
	for w in f.hive.branches:
		var n := []; var p: Vector2 = w.place; var c := m.land.cell_of(p)
		for h: float in [1.0, 2.6]:
			var k := 0; var near := 999.0
			for i in Garrison.MAX: if f.men.state[i] == Garrison.POST and Vector2(f.men.pos[i].x, f.men.pos[i].z).distance_to(p) < 110.0 and m.land.sees(f.men.pos[i] + Vector3(0, 1.35, 0), Vector3(p.x, m.land.ground(p.x, p.y) + h, p.y)): k += 1; near = minf(near, Vector2(f.men.pos[i].x, f.men.pos[i].z).distance_to(p))
			n.append("%d (nearest %d m)" % [k, near])
		print("FIGHT warrior %d at %s, %d m from the line, waiting %s, map says %s | seen by: low %s, tall %s" % [w.n, p, f.hold_z(p.x) - p.y, w.forward, "hidden" if f.horde.vis[c.y * Field.GW + c.x] == 0 else "seen", n[0], n[1]])
	get_tree().quit()
