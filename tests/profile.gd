extends Node
## The cross-section of the dug trenches in numbers: ground against the bottom, by metres across, seen towards the enemy.
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var land := m.land; await get_tree().process_frame
	for l in f.plan.lines.size():
		var w: PackedVector2Array = f.plan.lines[l]; var rows := {}; var bends := []; var gaps := []
		for k in range(2, w.size() - 2):
			var t := (w[k + 1] - w[k - 1]).normalized(); var o := Vector2(t.y, -t.x); if o.y > 0.0: o = -o
			var g0 := land.ground(w[k].x, w[k].y); gaps.append(w[k].distance_to(w[k + 1])); bends.append(rad_to_deg(absf((w[k + 1] - w[k]).angle_to(w[k] - w[k - 1]))))
			for i in range(-10, 11): var d := i * 0.4; rows.get_or_add(d, []).append(land.ground(w[k].x + o.x * d, w[k].y + o.y * d) - g0)
		gaps.sort(); bends.sort(); print("PROFILE line %d, %d points, %.2f m apart, bends middle %.0f ninth %.0f deg" % [l, w.size(), gaps[gaps.size() / 2], bends[bends.size() / 2], bends[bends.size() * 9 / 10]])
		if l in [0, 2]:
			for d: float in rows: var r: Array = rows[d]; r.sort(); print("PROFILE  %+.1f m: %.2f  %.2f  %.2f" % [d, r[r.size() / 10], r[r.size() / 2], r[r.size() * 9 / 10]])
	var off := []; for p in f.men.posts:
		if p.gun >= 0: continue
		var best := 99.0; for w: PackedVector2Array in f.plan.lines: for k in w.size(): best = minf(best, w[k].distance_to(Vector2(p.at.x, p.at.z)))
		off.append(best)
	off.sort(); print("PROFILE posts from the nearest trench point: %.2f %.2f %.2f" % [off[off.size() / 10], off[off.size() / 2], off[off.size() * 9 / 10]])
	get_tree().quit()
