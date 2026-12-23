class_name PuddlePlane
extends RefCounted
## Rechnet die waagerechte Spiegelebene für Pfützen und nasse Straßen (ohne Nodes): wie hoch sie liegt,
## wie sie dem Boden vor der Kamera folgt und wo eine Pfütze zu weit darüber oder darunter liegt. Dort
## blendet das Spiegelbild auf den Himmelsglanz zurück. Dieselbe Rechnung wie off_plane() steht in
## wet.gdshaderinc.
##
## Das Spiegelbild wird nach Richtung nachgeschlagen, nicht nach Ort: Was weit weg ist, stimmt deshalb
## auch neben der Ebene, nur Nahes sitzt dort um den doppelten Höhenunterschied versetzt.

## Messpunkte: Abstand vor dem Auge in Blickrichtung (m) → Gewicht. Nah zählt mehr, dort fällt ein Fehler auf
const PROBES := {0.0: 0.5, 2.5: 1.0, 5.0: 0.9, 9.0: 0.6, 15.0: 0.3}
const STEP := 0.1                ## so viel darf der nächste Punkt höher oder tiefer liegen, ohne als Hindernis zu gelten …
const SLOPE := 0.12              ## … und so viel je Meter Abstand
const GLIDE := 9.0               ## je s: so schnell folgt die Ebene dem Boden
const LEAP := 0.8                ## weiter daneben (Sprung, Brückenkante): erst ausblenden, dann neu ansetzen
const NEAR := 0.06               ## in dieser Höhe über oder unter der Ebene spiegelt eine Pfütze ganz …
const NEAR_PER_M := 0.045        ## … dazu je Meter Entfernung, weil der Versatz im Bild kleiner wird
const OUT := 2.2                 ## beim Vielfachen davon ist nichts mehr zu sehen
const FADE := 4.0                ## je s: ein- und ausblenden
const DAMP := Vector2(0.02, 0.1) ## Nässe, bei der die Spiegelung beginnt und voll da ist
const HOLLOW := 0.6              ## liegt der Boden so weit über dem Gelände, ist es eine Brücke oder ein Podest …
const HOLLOW_NEAR := 6.0         ## … und näher als hier (m) gibt es dann kein Bild: Von unten sähe man ihre Platte
const LAYER_SKIP := 64            ## Ebene 7: Gras und Regen, die Kamera der Pfützen lässt sie weg

var height := 0.0                ## Höhe der Ebene (Welt)
var strength := 0.0              ## 0 aus bis 1 ganz da
var _set := false


## Je Bild. ground: Höhe unter den Messpunkten (level), NAN = kein Boden; damp: wie nass es ist 0–1.
func follow(delta: float, ground: float, damp: float) -> void:
	var goal := 0.0
	if not is_nan(ground) and damp > DAMP.x:
		if not _set or (strength <= 0.0 and height != ground):
			height = ground
			_set = true
		if absf(ground - height) < LEAP:
			height = lerpf(height, ground, 1.0 - exp(-delta * GLIDE))
			goal = smoothstep(DAMP.x, DAMP.y, damp)
	strength = move_toward(strength, goal, delta * FADE)


func forget() -> void:
	strength = 0.0
	_set = false


## Höhe der Ebene aus den Messpunkten: [Abstand, Höhe] von nah nach fern, NAN = nichts getroffen,
## INF = Brücke. Was aus dem Boden herausragt (Kiste, Mauer), zählt nicht. Rückgabe NAN: keine Ebene.
static func level(hits: Array[Vector2]) -> float:
	var sum := 0.0
	var weight := 0.0
	var last := Vector2(NAN, NAN)
	for h in hits:
		if is_inf(h.y) and h.x < HOLLOW_NEAR:
			return NAN
		if not is_finite(h.y) or (not is_nan(last.y) and absf(h.y - last.y) > STEP + SLOPE * (h.x - last.x)):
			continue
		last = h
		var w: float = PROBES.get(h.x, 0.5)
		sum += h.y * w
		weight += w
	return sum / weight if weight > 0.0 else NAN


## Wie viel vom Spiegelbild bleibt: dy = Höhe der Pfütze über der Ebene, far = Entfernung vom Auge.
static func off_plane(dy: float, far: float) -> float:
	var room := NEAR + NEAR_PER_M * far
	return 1.0 - smoothstep(room, room * OUT, absf(dy))


## Kamera im Spiegelbild des Auges unter der Ebene, mit gespiegelter Blickrichtung. Ihr Bild ist
## seitenverkehrt zum Hauptbild (uv).
static func camera(eye: Transform3D, y: float) -> Transform3D:
	var b := eye.basis.orthonormalized()
	var o := eye.origin
	return Transform3D(Basis(-_flip(b.x), _flip(b.y), _flip(b.z)), Vector3(o.x, 2.0 * y - o.y, o.z))


## Wo das Spiegelbild einer Stelle des Hauptbilds steht (0–1, oben links beginnend).
static func uv(screen: Vector2) -> Vector2:
	return Vector2(1.0 - screen.x, screen.y)


## Sieht die Kamera überhaupt Boden? Sonst braucht es kein Spiegelbild. fov senkrecht in Grad.
static func looks_down(eye: Basis, fov: float) -> bool:
	return -eye.z.normalized().y < sin(deg_to_rad(fov * 0.5)) + absf(eye.x.normalized().y)


static func _flip(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.y, v.z)
