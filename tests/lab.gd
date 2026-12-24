extends Node
## A row a second for each side.  --led=left|right|none|both  --secs=n --speed=n --csv=name --shots=t1,t2
var m: Lab
var f: FileAccess
var next := 0.0
var shots: Array = []
var last := [0, 0]

func _ready() -> void:
	m = get_parent(); var fx := float(m.arg("fixed", "0")); m.fixed = 0.0 if fx <= 0.0 else 1.0 / (60.0 if fx == 1.0 else fx); m.rate = float(m.arg("speed", "1"))
	for s: String in m.arg("shots", "").split(",", false): shots.append(float(s))
	f = FileAccess.open("res://_scratch/%s.csv" % m.arg("csv", "lab"), FileAccess.WRITE)
	f.store_line("t,aliveL,aliveR,killedL,killedR,menL,menR,gunsL,gunsR,leakL,leakR,waitL,waitR,ledL,ledR,rush")

func _process(_d: float) -> void:
	var w := m.swarm
	if m.clock >= next:
		next += 1.0
		f.store_line(",".join([snappedf(m.clock, 0.1), w.alive(0), w.alive(1), w.killed(0), w.killed(1), m.sides[0].alive(), m.sides[1].alive(), m.sides[0].firing(), m.sides[1].firing(), w.leaked(0), w.leaked(1), w.waiting(0), w.waiting(1), w.led(0), w.led(1), m.rushes].map(func(v): return str(v))))
	if not shots.is_empty() and m.clock >= shots[0]:
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%d.jpg" % [m.arg("csv", "lab"), int(shots.pop_front())], 0.88)
	if m.clock > float(m.arg("secs", "60")):
		print("LAB led=%d t=%d lost L %.0f R %.0f | men %d/%d guns %d/%d killed %d/%d leaked %d/%d fired %d hit %d steps %d rushes %d warrior deaths %s rushsizes %s" % [m.led_side, m.clock, m.sides[0].lost_at, m.sides[1].lost_at, m.sides[0].alive(), m.sides[1].alive(), m.sides[0].firing(), m.sides[1].firing(), w.killed(0), w.killed(1), w.leaked(0), w.leaked(1), m.fired, m.hits, m.steps, m.rushes, m.warriors.map(func(q): return q.get("died", -1.0)), m.sizes])
		for s in 2:
			var y := w.out.slice(848 + s * 6, 854 + s * 6); var z := w.out.slice(860 + s * 6, 866 + s * 6)
			print("WHY side %d  gun hid/seen %d/%d  rifle %d/%d  shell %d/%d   of them led: gun %d/%d rifle %d/%d shell %d/%d" % ([s] + Array(y) + Array(z)))
		get_tree().quit()
