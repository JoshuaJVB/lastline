extends Node
## TEST ONLY: what the look ahead says for each place of the lascannon, everything known, from the start. Beside it: recorded runs.
func _ready() -> void:
	var m: Trial = get_parent(); var t0 := Time.get_ticks_msec()
	for at: String in m.arg("places", "Left;Right;0,-118").split(";"):
		var p: Vector2 = Trial.LAS.get(at, Vector2.INF); if at.contains(","): p = Vector2(float(at.split(",")[0]), float(at.split(",")[1]))
		var w := Watch.new(); w.setup(m, 7, p); m.watch = w; var k := Mind.new(); k.setup(m, 7); var b := m.bodies.filter(func(o: Trial.Body) -> bool: return o.kind == 3); var all := range(9); var line := []
		for g: Array in [[-1, -1], [8, 8], [8, -1], [-1, 8], [0, 0], [1, 1], [2, 2], [3, 3]]:
			var f := Foresee.new(); var t := Time.get_ticks_usec(); var v := f.run(k, b, g, all); line.append("%s: %d fell %d men %d beasts %d las hits %.1f silent %d (%d us)" % [g, v, f.over, f.men_left, f.alive, f.las_hits, f.silent, Time.get_ticks_usec() - t])
		print("FORESEE ", at, "\n   ", "\n   ".join(line))
	get_tree().quit()
