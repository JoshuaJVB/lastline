extends Node
## A gun brood dies while its bugs wait: are they cut off, in chaos for a while, then on their own? And does a new brood take over?
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var h := f.hive; var r: Overmind.Branch = null
	while r == null:
		await get_tree().process_frame
		for x in h.branches: if x.lead >= 0 and h.broods[x.lead].kind == Overmind.GUN and f.horde.led(x.lead) > 1500 and x.rush <= 0.0: r = x; break
	var u := h.broods[r.lead]; var led := f.horde.led(u.q); var shock := f.horde.out[4]; var t := f.clock
	for s in h.of(u): h.hurt(s.n, 999.0)
	while f.clock < t + 1.0: await get_tree().process_frame
	print("CUTOFF at %.0f s: brood %d led %d, in chaos %d. One second after its death: led %d, in chaos %d" % [t, u.q, led, shock, f.horde.led(u.q), f.horde.out[4]]); var bad := int(f.horde.led(u.q) > 0) + int(f.horde.out[4] < shock + led / 3)
	while f.clock < t + 9.0: await get_tree().process_frame
	print("CUTOFF nine seconds after: in chaos %d" % f.horde.out[4]); bad += int(f.horde.out[4] > led / 10)
	while h.living(u) == 0 and f.clock < t + 60.0: await get_tree().process_frame
	print("CUTOFF a new brood after %.0f s" % (f.clock - t)); bad += int(h.living(u) != 3)
	while f.horde.led(u.q) < 1000 and f.clock < t + 120.0: await get_tree().process_frame
	print("CUTOFF it leads %d after %.0f s" % [f.horde.led(u.q), f.clock - t]); bad += int(f.horde.led(u.q) < 1000); print("CUTOFF done, %d bad" % bad); get_tree().quit()
