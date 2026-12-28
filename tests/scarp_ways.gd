extends Node
## Which way they go, and how fast the picture comes. Logs, every 20 s of the battle, how many are in each way up and how many have come out on the high land; quits at --until=.
const WAYS := {"slide": [Vector2(-105, -250), Vector2(160, 0)], "spur top": [Vector2(-225, -270), Vector2(-140, -60)], "spur flank": [Vector2(-290, -230), Vector2(-218, -60)], "spur tip": [Vector2(-200, -330), Vector2(-125, -270)], "canyon": [Vector2(260, -130), Vector2(375, 150)], "west wall": [Vector2(-450, -150), Vector2(-240, -50)], "east wall": [Vector2(165, -150), Vector2(255, -60)], "high land": [Vector2(-450, 60), Vector2(255, 940)]}
var m: Scarp; var next := 20.0; var until := 180.0; var at := 0; var frames := 0
func _ready() -> void: m = get_parent(); until = float(m.arg("until", "180")); at = Time.get_ticks_usec(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	frames += 1; if m.clock < next: return
	var t := Time.get_ticks_usec(); var s := "WAYS %3d s  alive %6d  through %6d  %.1f ms a frame |" % [int(m.clock), m.horde.alive(), m.horde.leaked(), (t - at) / 1000.0 / frames]; at = t; frames = 0; next += 20.0
	for k: String in WAYS: s += "  %s %d" % [k, count(WAYS[k][0], WAYS[k][1])]
	print(s); if m.clock > until: get_tree().quit()
func count(a: Vector2, b: Vector2) -> int:
	var n := 0; for j in range(int((a.y + 500) / 8), int((b.y + 500) / 8)): for i in range(int((a.x + 450) / 8), int((b.x + 450) / 8)): n += m.horde.coarse[Horde.CW * Horde.CH + j * Horde.CW + i]
	return n
