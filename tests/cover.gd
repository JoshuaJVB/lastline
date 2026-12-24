extends Node
## Where led bugs think they may wait (20-100 m from the held trench): how much of it is really hidden from the men there?
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var l := m.land; var p := m.plan
	for at: float in [20.0, 100.0]:
		while f.clock < at: await get_tree().process_frame
		var eyes: Array[Vector3] = []
		for i in Garrison.MAX: if f.men.state[i] == Garrison.POST: eyes.append(f.men.pos[i] + Vector3(0, 1.35, 0))
		var tell := {true: [], false: []}
		for j in range(120, 300, 2): for i in range(44, 406, 2):       # waiting ground, and all the rest of it, for comparison
			var x := i * 2.0 - 449.0; var z := j * 2.0 - 499.0; var d := f.hold_z(x) - z
			if d < 20.0 or d > 100.0: continue
			var b := Vector3(x, l.ground(x, z) + 1.0, z); var c := 0
			for e in eyes: if Vector2(e.x - x, e.z - z).length() < 62.0 and l.sees(e, b): c += 1
			tell[f.horde.vis[j * Field.GW + i] == 0].append(c)
		var per := []; per.resize(12); per.fill(0)
		for j in range(120, 300): for i in range(24, 426):
			var x := i * 2.0 - 449.0; var d := f.hold_z(x) - (j * 2.0 - 499.0)
			if d >= 20.0 and d <= 100.0 and absf(x) < 408.0 and f.horde.vis[j * Field.GW + i] == 0: per[Garrison.sec_of(x)] += 4
		print("FIGHT hidden ground, square metres per sector: %s" % [per])
		for w: bool in [true, false]:
			var a: Array = tell[w]; a.sort(); print("FIGHT cover land %d at %d s: %s, %d spots: men who could shoot a bug there: half the spots %d or fewer, worst tenth %d or more" % [Front.number, at, "where they wait" if w else "everywhere else", a.size(), a[a.size() / 2], a[a.size() * 9 / 10]])
	get_tree().quit()
