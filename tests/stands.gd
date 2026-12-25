extends Node
## Does anything stand in the air? Gap under each machine gun's tripod and under its gunner.  --test=stands
func _ready() -> void:
	var m: Front = get_parent(); var p := m.fight.plan; var land := m.land; await get_tree().process_frame
	for part: Array in [["trench", 0, 47], ["fort", 47, p.guns.size()]]:
		var under := []; var lows := []; var man := []
		for i in range(part[1], part[2]):
			var g := p.guns[i]; var y := Basis(Vector3.UP, -g.yaw); var f := g.pos.y - 1.10; var gaps := []
			for o: Vector3 in [Vector3(0.44, 0, -0.45), Vector3(-0.44, 0, -0.45), Vector3(0, 0, 0.7)]: var q := g.pos + y * o; gaps.append(f - land.ground(q.x, q.z))
			under.append(gaps.max()); lows.append(gaps.min()); var w := g.pos + y * Looks.GRIP; man.append(maxf(w.y, land.ground(w.x, w.z)) - land.ground(w.x, w.z))
		for a: Array in [["highest foot", under], ["lowest foot", lows], ["gunner above ground", man]]: a[1].sort(); var l: Array = a[1]; print("STANDS %s %s: least %.2f quarter %.2f middle %.2f three quarters %.2f most %.2f" % [part[0], a[0], l[0], l[l.size() / 4], l[l.size() / 2], l[l.size() * 3 / 4], l[-1]])
	get_tree().quit()
