class_name FrameStats
extends RefCounted
## Frame-Zeiten sammeln und zusammenfassen (für --perf): Mittel, 99. Perzentil, Maximum, Ruckler.

const HITCH_MS := 33.3   ## länger als zwei Frames bei 60 fps: sichtbarer Ruckler

var ms := PackedFloat32Array()


func add(frame_ms: float) -> void:
	ms.append(frame_ms)


## {frames, avg_ms, fps, p99_ms, max_ms, hitches}
func summary() -> Dictionary:
	if ms.is_empty():
		return {"frames": 0, "avg_ms": 0.0, "fps": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "hitches": 0}
	var sorted := ms.duplicate()
	sorted.sort()
	var total := 0.0
	var hitches := 0
	for v in ms:
		total += v
		if v > HITCH_MS:
			hitches += 1
	var avg := total / ms.size()
	return {
		"frames": ms.size(), "avg_ms": avg, "fps": 1000.0 / avg if avg > 0.0 else 0.0,
		"p99_ms": sorted[mini(int(ms.size() * 0.99), ms.size() - 1)], "max_ms": sorted[-1], "hitches": hitches,
	}


func text() -> String:
	var s := summary()
	return "%d Frames, %.0f fps im Mittel (%.1f ms), 99 %% unter %.1f ms, längster %.1f ms, %d Ruckler über %.0f ms" % [
		s.frames, s.fps, s.avg_ms, s.p99_ms, s.max_ms, s.hitches, HITCH_MS]
