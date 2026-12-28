extends Node
## The battle for the cliff wall in numbers, every 20 s; what the officers said at the end. --until=
var m: Scarp; var next := 0.0; var until := 300.0; var at := 0; var frames := 0
func _ready() -> void: m = get_parent(); until = float(m.arg("until", "300")); at = Time.get_ticks_usec(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	frames += 1; if m.clock < next: return
	var t := Time.get_ticks_usec(); next += 20.0; var h := m.men
	print("FIGHT %3d s | men %s of %s left %s | fell %s | bugs %d killed %d past %d gants %d standing %d shots %d | why %s | held %s | canyon %d breach %d | %.1f ms" % [int(m.clock), h.living, h.born, h.left, h.fallen, m.horde.alive(), m.horde.killed(), m.horde.leaked(), m.horde.gants_alive(), m.horde.gants_standing(), m.horde.gants_shots(), m.horde.why().slice(0, 3), m.plan.trenches.map(func(q: Holdings.Ditch) -> String: return "".join(q.secs.map(func(s: Holdings.Section) -> String: return "." if s.lost else "#"))), m.count(Vector2(230, -130), Vector2(375, 230)), m.count(Vector2(-110, -200), Vector2(160, 20)), (t - at) / 1000.0 / frames]); at = t; frames = 0
	if m.clock > until or m.over >= 0.0 and m.clock > m.over + 20.0: print("\n".join(m.log_)); get_tree().quit()
