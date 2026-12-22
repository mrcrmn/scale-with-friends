class_name CarDamage
extends RefCounted
## Schäden eines Autos: eine kurze Liste von Treffern aus Stelle, Richtung und Stärke, alles am
## Fahrzeug gemessen (Meter, -Z vorn). Das Blech dellt danach der Shader ein (dents.gdshaderinc),
## auf jedem Rechner gleich; übertragen und gespeichert werden nur die Treffer. Reine Optik.
##
## Die Werte sind schon beim Eintragen auf das Netzformat gerundet: Host, Gast und Spielstand rechnen
## deshalb mit genau denselben Zahlen.

## Was gemeldet wird: ein Treffer, eine Schramme oder ein Aufprall auf breiter Front (Wand)
enum Kind { HIT, SCRAPE, WIDE }

const MAX := 10                ## so viele Treffer kennt der Shader (MAX_HITS)
const MERGE := 0.42            ## m: nähere Treffer werden zu einem stärkeren
const LEAST := 0.04            ## schwächere Treffer hinterlassen nichts
const BYTES := 6               ## je Treffer: Ort in 5-cm-Schritten, Richtung, Stärke
const STEP := 0.05
const VERSION := 1
const SIDE_BY_SIDE := 0.55     ## m: so weit links und rechts der Mitte sitzen die zwei Dellen eines breiten Aufpralls
## Aufprall (m/s senkrecht zum Blech) → Stärke: darunter nichts, ab FULL voll eingedrückt
const SOFT := 1.2
const FULL := 14.5
## Maße der Delle bei Stärke 0 und 1; dieselben Zahlen stehen im Shader
const RADIUS := Vector2(0.24, 0.82)
const DEPTH := Vector2(0.012, 0.23)

var at := PackedVector3Array()
var dir := PackedVector3Array()        ## wohin das Blech gedrückt wird
var power := PackedFloat32Array()      ## 0..1
var parts: LooseParts                  ## Teile, die abfallen können (nur der Van)


func _init(loose: LooseParts = null) -> void:
	parts = loose


## Stärke eines Aufpralls mit diesem Tempo (m/s) senkrecht zum Blech.
static func strength(closing: float) -> float:
	return clampf((closing - SOFT) / (FULL - SOFT), 0.0, 1.0)


func is_empty() -> bool:
	return power.is_empty() and (parts == null or parts.is_empty())


func clear() -> void:
	at.clear()
	dir.clear()
	power.clear()
	if parts:
		parts.clear()


## Meldung eintragen, siehe Kind. false, wenn sich nichts geändert hat.
func take(kind: Kind, where: Vector3, way: Vector3, strong: float) -> bool:
	match kind:
		Kind.SCRAPE:
			return scrape(where, way, strong)
		Kind.WIDE:
			# Zwei Dellen, aber nur ein Stoß: Die Anbauteile bekommen ihn einmal ab
			var side := way.cross(Vector3.UP).normalized() * SIDE_BY_SIDE
			var done := add(where - side, way, strong)
			return add(where + side, way, strong, false) or done
	return add(where, way, strong)


## Treffer eintragen. false, wenn man davon nichts sieht. jolt: reißt auch an den Anbauteilen.
func add(where: Vector3, way: Vector3, strong: float, jolt := true) -> bool:
	if strong < LEAST or not where.is_finite() or not way.is_finite() or way.length_squared() < 0.0001:
		return false
	where = _snap(where)
	way = _snap_dir(way.normalized())
	strong = _snap_power(minf(strong, 1.0))
	if parts and jolt:
		parts.strike(where, strong)
	var i := _near(where, way, MERGE)
	if i < 0 and power.size() >= MAX:
		# Voll: Der neue Treffer geht im nächsten an derselben Seite auf, sonst weicht der schwächste
		i = _near(where, way, 1.2)
		if i < 0:
			i = _weakest()
			if power[i] >= strong:
				return false
			_put(i, where, way, strong)
			return true
	if i < 0:
		at.append(where)
		dir.append(way)
		power.append(strong)
		return true
	var a := power[i] * power[i]
	var b := strong * strong
	var k := b / (a + b)
	_put(i, _snap(at[i].lerp(where, k)), _snap_dir(dir[i].lerp(way, k).normalized()), _snap_power(minf(sqrt(a + b), 1.0)))
	return true


## Schramme: hinterlässt nur etwas, wo noch kein stärkerer Treffer sitzt. So wird aus langem
## Entlangschleifen eine Reihe von Kratzern und kein Krater.
func scrape(where: Vector3, way: Vector3, strong: float) -> bool:
	if not where.is_finite() or not way.is_finite():
		return false
	where = _snap(where)               # wie in add(), sonst entscheidet das Runden anders als hier
	var i := _near(where, way.normalized(), MERGE)
	return add(where, way, strong) if i < 0 or power[i] < strong * 0.9 else false


func _put(i: int, where: Vector3, way: Vector3, strong: float) -> void:
	at[i] = where
	dir[i] = way
	power[i] = strong


## Nächster Treffer auf derselben Seite, höchstens so weit weg; -1 = keiner.
func _near(where: Vector3, way: Vector3, reach: float) -> int:
	var best := -1
	var dist := reach
	for i in power.size():
		var d := at[i].distance_to(where)
		if d < dist and dir[i].dot(way) > 0.3:
			best = i
			dist = d
	return best


func _weakest() -> int:
	var best := 0
	for i in power.size():
		if power[i] < power[best]:
			best = i
	return best


## Summe aller Stärken, abgefallene Teile zählen mit. Danach richtet sich der Preis.
func total() -> float:
	var sum := 0.0
	for p in power:
		sum += p
	return sum + (parts.missing() * 0.35 if parts else 0.0)


# --- Form (wie im Shader, ohne die feinen Falten) ----------------------------------------------

## So weit verschiebt sich das Blech an dieser Stelle.
func push(p: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for i in power.size():
		var d := (p - at[i]) * _stretch(dir[i])
		var r := lerpf(RADIUS.x, RADIUS.y, power[i])
		var q := d.length_squared() / (r * r)
		if q < 1.0:
			out += dir[i] * lerpf(DEPTH.x, DEPTH.y, power[i]) * (1.0 - q) * (1.0 - q)
	return out


## Dellen sind breiter als hoch und in der Tiefe rund.
static func _stretch(way: Vector3) -> Vector3:
	return Vector3(lerpf(0.78, 1.0, absf(way.x)), 1.12, lerpf(0.78, 1.0, absf(way.z)))


## Ein flaches Schild (zeigt nach +Z, halbe Größe half) auf das verbeulte Blech legen: Es folgt den vier
## Ecken und liegt auf der höchsten Stelle auf, statt im Blech zu verschwinden.
func lay(xf: Transform3D, half: Vector2) -> Transform3D:
	if power.is_empty():
		return xf
	var n := xf.basis.z.normalized()
	var sink := PackedFloat32Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		sink.append(push(xf * Vector3(c.x * half.x, c.y * half.y, 0.0)).dot(n))
	var mid := (sink[0] + sink[1] + sink[2] + sink[3]) * 0.25
	if absf(mid) < 0.0005 and absf(sink[4]) < 0.0005:
		return xf
	var tilt_x := (sink[1] + sink[3] - sink[0] - sink[2]) * 0.5       # rechts minus links
	var tilt_y := (sink[2] + sink[3] - sink[0] - sink[1]) * 0.5
	var over := maxf(sink[4] - mid, 0.0)
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sy := -1.0 if i < 2 else 1.0
		over = maxf(over, sink[i] - (mid + tilt_x * 0.5 * sx + tilt_y * 0.5 * sy))
	var b := Basis(Vector3.UP, -atan2(tilt_x, half.x * 2.0)) * Basis(Vector3.RIGHT, atan2(tilt_y, half.y * 2.0))
	return Transform3D(xf.basis * b, xf.origin + n * (mid + over))


# --- Netz und Spielstand -----------------------------------------------------------------------

func pack() -> PackedByteArray:
	var out := PackedByteArray([VERSION, power.size()])
	for i in power.size():
		var o := _oct(dir[i])
		for v: float in [at[i].x, at[i].y, at[i].z]:
			out.append(roundi(v / STEP) + 128)
		out.append(o.x)
		out.append(o.y)
		out.append(roundi(power[i] * 255.0))
	if parts:
		out.append_array(parts.pack())
	return out


## Stand übernehmen. Kaputte oder fremde Daten ergeben ein heiles Auto.
func unpack(data: PackedByteArray) -> void:
	clear()
	if data.size() < 2 or data[0] != VERSION:
		return
	var n := mini(data[1], MAX)
	if data.size() < 2 + n * BYTES:
		return
	for i in n:
		var o := 2 + i * BYTES
		at.append(Vector3(data[o] - 128, data[o + 1] - 128, data[o + 2] - 128) * STEP)
		dir.append(_unoct(data[o + 3], data[o + 4]))
		power.append(data[o + 5] / 255.0)
	if parts:
		parts.unpack(data.slice(2 + data[1] * BYTES))


static func _snap(p: Vector3) -> Vector3:
	p = p.clampf(-127.0 * STEP, 127.0 * STEP)
	return Vector3(roundi(p.x / STEP), roundi(p.y / STEP), roundi(p.z / STEP)) * STEP


static func _snap_power(p: float) -> float:
	return roundi(p * 255.0) / 255.0


static func _snap_dir(v: Vector3) -> Vector3:
	var o := _oct(v)
	return _unoct(o.x, o.y)


## Richtung in zwei Bytes: auf ein Oktaeder projiziert und aufgeklappt.
static func _oct(v: Vector3) -> Vector2i:
	v /= absf(v.x) + absf(v.y) + absf(v.z)
	var p := Vector2(v.x, v.y)
	if v.z < 0.0:
		p = Vector2((1.0 - absf(v.y)) * _sgn(v.x), (1.0 - absf(v.x)) * _sgn(v.y))
	return Vector2i(roundi(p.x * 127.0) + 127, roundi(p.y * 127.0) + 127)


static func _unoct(a: int, b: int) -> Vector3:
	var p := Vector2(a - 127, b - 127) / 127.0
	var v := Vector3(p.x, p.y, 1.0 - absf(p.x) - absf(p.y))
	if v.z < 0.0:
		v = Vector3((1.0 - absf(p.y)) * _sgn(p.x), (1.0 - absf(p.x)) * _sgn(p.y), v.z)
	return v.normalized()


static func _sgn(x: float) -> float:
	return 1.0 if x >= 0.0 else -1.0
