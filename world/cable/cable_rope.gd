class_name CableRope
extends RefCounted
## Rechenkern eines Kabels: Punkte mit fester Teillänge, dazwischen starre Stücke.
## Kennt keine Nodes. Hindernisse kommen als Berührungsebenen herein (`touch`),
## Kräfte auf Körper kommen je Berührung heraus (`push_on`).
##
## Ablauf je Schritt: Bewegung vorhersagen, dann abwechselnd alle Längen auf einmal
## (Dreiecksgleichungen, darum bleibt das Kabel auch straff exakt lang) und alle
## Berührungen mit Reibung lösen. Kein Punkt wandert je Schritt weiter als `REACH`,
## und Ebenen gibt es für alles in diesem Abstand: So kommt nichts durch dünne Beine.

## Halbe Dicke des Kabels
const RADIUS := 0.009
## So weit vor dem Kabel werden Hindernisse gesucht; zugleich der weiteste Weg je Schritt
const REACH := 0.07
const MAX_MOVE := REACH * 0.92
## Masse eines Meters Kabel
const KG_PER_M := 0.1
## Dehnbarkeit: hält die Gleichungen lösbar, wenn beide Enden fest sind
const SOFT := 0.0008
const ROUNDS := 4
## Runden, wenn das Kabel straff ist: dann muss der Zug um alle Ecken laufen
const ROUNDS_TIGHT := 5
const TIGHT := 12.0
const GRAVITY := 9.81
## Reibung am Boden und an Gegenständen
const GRIP := 0.55
## So weit darf eine haftende Stelle je Schritt kriechen (m)
const STICK := 2e-5
## Größter Zug und Druck, mit dem gerechnet wird (N)
const MAX_FORCE := 600.0
## Luftwiderstand und innere Reibung: Anteil der Geschwindigkeit, der je Sekunde verloren geht
const DRAG := 1.6
## Straff oder fast in Ruhe dämpft es viel stärker, sonst zittert es
const DRAG_TIGHT := 18.0
const SLOW := 0.06
## Härte des Arms, der das Ende hält (N/m)
const ARM := 260.0
## Weiter als so zieht der Arm nicht, egal wo die Hand ist: höchstens ARM * ARM_REACH Newton
const ARM_REACH := 0.35
## Berührungen dicht neben einem festen Punkt zählen nicht: Der freie Nachbar müsste sie über
## einen winzigen Hebel ausgleichen und flöge davon
const LEVER := 0.03
const FAR := 1e6
## Drall des Kabels (m/s²)
const CROOKED := 0.25
## Enger als so biegt sich das Kabel nur ungern (Anteil der gestreckten Länge zweier Stücke)
const BEND := 0.86
const BEND_FIRM := 0.12

var pos := PackedVector3Array()
var vel := PackedVector3Array()
## Beweglichkeit je Punkt: 1 frei, 0 fest
var free := PackedFloat32Array()
## Zugkraft je Stück in N, aus dem letzten Schritt
var pull := PackedFloat32Array()
## Länge eines Stücks
var seg := 0.1
## Festes Ende (Punkt 0) und freies Ende: fest, gehalten oder lose
var anchored := true
var anchor := Vector3.ZERO
var held := false
var pinned := false
## Ziel des freien Endes: Hand oder Dose
var goal := Vector3.ZERO

# Berührungen dieses Schritts: Stück, Stelle darauf, Ebene, Geschwindigkeit des Körpers
var hit_seg := PackedInt32Array()
var hit_t := PackedFloat32Array()
var hit_n := PackedVector3Array()
var hit_d := PackedFloat32Array()
var hit_v := PackedVector3Array()
var hit_body := PackedInt32Array()
var _hit_l := PackedFloat32Array()
var _hit_f := PackedVector3Array()

## Eingeklemmte Punkte: Haltekraft in N, 0 = nicht eingeklemmt
var clamp_hold := PackedFloat32Array()
var clamp_v := PackedVector3Array()
## So schnell kriecht ein eingeklemmter Punkt höchstens heraus (m/s)
const CREEP := 0.25

var _old := PackedVector3Array()
var _dir := PackedVector3Array()
var _lam := PackedFloat32Array()
var _sum := PackedFloat32Array()
var _e := PackedFloat32Array()
var _r := PackedFloat32Array()
var _dt := 1.0 / 120.0
var _tight := false
var _pick := PackedInt32Array()
var _blk := PackedFloat64Array()
var _pred := PackedVector3Array()
var _rest := PackedVector3Array()
var _h := PackedFloat32Array()
var _over := PackedFloat32Array()
var _load := PackedVector3Array()
var _load_at := PackedInt32Array()
var _hc := PackedFloat32Array()
var _hn := PackedFloat32Array()
var _nrm := PackedVector3Array()


## Legt das Kabel entlang eines Wegs aus: gleichmäßig verteilt, feste Gesamtlänge
func setup(points: PackedVector3Array, length: float, pieces: int) -> void:
	seg = length / pieces
	var n := pieces + 1
	pos = points if points.size() == n else spread(points, n)
	vel.resize(n)
	vel.fill(Vector3.ZERO)
	free.resize(n)
	free.fill(1.0)
	clamp_hold.resize(n)
	clamp_hold.fill(0.0)
	clamp_v.resize(n)
	clamp_v.fill(Vector3.ZERO)
	pull.resize(pieces)
	pull.fill(0.0)
	_dir.resize(pieces)
	_lam.resize(pieces)
	_sum.resize(pieces)
	_e.resize(pieces)
	_r.resize(pieces)
	_over.resize(pieces)
	_load.resize(pieces)
	_load.fill(Vector3.ZERO)
	_load_at.resize(pieces)
	# Berührungen des alten Kabels zählen Stücke, die es vielleicht nicht mehr gibt
	clear_hits()
	_tight = false
	anchor = pos[0]
	goal = pos[n - 1]


## Verteilt n Punkte in gleichen Abständen über einen Linienzug
static func spread(points: PackedVector3Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var total := length_of(points)
	if points.is_empty() or total <= 0.0:
		out.resize(n)
		out.fill(points[0] if points.size() > 0 else Vector3.ZERO)
		return out
	var k := 0
	var done := 0.0
	for i in n:
		var want := total * i / (n - 1)
		while k < points.size() - 2 and done + points[k].distance_to(points[k + 1]) < want:
			done += points[k].distance_to(points[k + 1])
			k += 1
		var part := maxf(points[k].distance_to(points[k + 1]), 1e-6)
		out.append(points[k].lerp(points[k + 1], clampf((want - done) / part, 0.0, 1.0)))
	return out


static func length_of(points: PackedVector3Array) -> float:
	var l := 0.0
	for i in points.size() - 1:
		l += points[i].distance_to(points[i + 1])
	return l


func length() -> float:
	return seg * _dir.size()


func end() -> Vector3:
	return pos[pos.size() - 1]


## Punkte vor dem letzten Schritt
func before() -> PackedVector3Array:
	return _old if _old.size() == pos.size() else pos


## Abstand zwischen Hand und Kabelende: so weit zieht das Kabel den Stecker aus der Hand
func gap() -> float:
	return end().distance_to(goal) if held else 0.0


func clear_hits() -> void:
	hit_seg.clear()
	hit_t.clear()
	hit_n.clear()
	hit_d.clear()
	hit_v.clear()
	hit_body.clear()
	clamp_hold.fill(0.0)


## Meldet ein Hindernis: `at` liegt auf seiner Oberfläche, `n` zeigt zum Kabel
func touch(piece: int, t: float, at: Vector3, n: Vector3, v := Vector3.ZERO, body := -1) -> void:
	hit_seg.append(piece)
	hit_t.append(t)
	hit_n.append(n)
	hit_d.append(n.dot(at) + RADIUS)
	hit_v.append(v)
	hit_body.append(body)


## Klemmt Punkt i ein: `hold` ist die Reibung unter dem Gewicht (N), `v` das Tempo des
## Körpers. Zieht das Kabel stärker, kriecht der Punkt langsam heraus.
func pinch(i: int, hold: float, v := Vector3.ZERO) -> void:
	var net := pull_at(i)
	var over := net.length() - hold
	clamp_hold[i] = hold
	clamp_v[i] = v
	if over > 0.0:
		clamp_v[i] += net.normalized() * minf(CREEP, over * 0.02)


## Kraft in N, mit der das Kabel an Punkt i zieht
func pull_at(i: int) -> Vector3:
	var f := Vector3.ZERO
	if i > 0:
		f += (pos[i - 1] - pos[i]).normalized() * maxf(0.0, pull[i - 1])
	if i < pull.size():
		f += (pos[i + 1] - pos[i]).normalized() * maxf(0.0, pull[i])
	return f


## Kraft in N, mit der das Kabel im letzten Schritt auf Berührung k gedrückt hat
func push_on(k: int) -> Vector3:
	var to_n := KG_PER_M * seg / (_dt * _dt)
	return -(hit_n[k] * _hit_l[k] + _hit_f[k]) * to_n


func hit_point(k: int) -> Vector3:
	var i := hit_seg[k]
	return pos[i].lerp(pos[i + 1], hit_t[k])


## Ein Schritt. Lange Frames werden gekürzt, das Kabel wird dann nur langsamer.
func step(delta: float) -> void:
	_dt = clampf(delta, 1.0 / 480.0, 1.0 / 60.0)
	var n := pos.size()
	var last := n - 1
	_old = pos.duplicate()
	var keep := maxf(0.0, 1.0 - (DRAG_TIGHT if _tight else DRAG) * _dt)
	var calm := maxf(0.0, 1.0 - DRAG_TIGHT * _dt)
	var fall := Vector3(0, -GRAVITY * _dt, 0)
	for i in n:
		if clamp_hold[i] > 0.0:
			free[i] = 0.0
			pos[i] += (clamp_v[i] * _dt).limit_length(MAX_MOVE)
			continue
		free[i] = 1.0
		var v := vel[i]
		v *= calm if v.length_squared() < SLOW * SLOW else keep
		# Kein Kabel ist ganz gerade: Ohne den kleinen Drall blieben Bögen aufrecht stehen
		v += fall + Vector3(sin(i * 0.6), 0, cos(i * 0.8)) * (CROOKED * _dt)
		pos[i] += (v * _dt).limit_length(MAX_MOVE)
	if anchored:
		free[0] = 0.0
		pos[0] = _old[0] + (anchor - _old[0]).limit_length(MAX_MOVE)
	if pinned:
		free[last] = 0.0
		pos[last] = _old[last] + (goal - _old[last]).limit_length(MAX_MOVE)
	elif held:
		# Genau die Beweglichkeit einer Feder der Härte ARM über einen Schritt
		free[last] = KG_PER_M * seg / (ARM * _dt * _dt)
		pos[last] = _old[last] + (goal - _old[last]).limit_length(ARM_REACH)
	_pred = pos.duplicate()
	if held and _tight and not pinned:
		# Der Newton-Schritt fängt besser dort an, wo das Ende gerade ist
		pos[last] = _old[last]
	if not _tight:
		_sum.fill(0.0)
	_hit_l.resize(hit_seg.size())
	_hit_l.fill(0.0)
	_hit_f.resize(hit_seg.size())
	_hit_f.fill(Vector3.ZERO)
	for k in hit_seg.size():
		hit_d[k] += hit_n[k].dot(hit_v[k]) * _dt
		var i := hit_seg[k]
		var t := hit_t[k]
		if free[i] * (1.0 - t) * (1.0 - t) + free[i + 1] * t * t < LEVER:
			hit_d[k] = -FAR
	if _tight:
		_warm()
	for r in ROUNDS_TIGHT if _tight else ROUNDS:
		if _tight:
			_solve_tight()
			continue
		_solve_bend()
		_solve_length()
		_solve_hits()
	if _tight:
		_push_out()
	var to_n := KG_PER_M * seg / (_dt * _dt)
	var most := 0.0
	for i in _sum.size():
		pull[i] = _sum[i] * to_n
		most = maxf(most, pull[i])
	_tight = most > TIGHT
	if _tight:
		_keep_load()
	# Alle gleich stark kürzen: Lagen, die vorher vor jeder Ebene lagen, bleiben so davor
	var far := 0.0
	for i in n:
		far = maxf(far, pos[i].distance_squared_to(_old[i]))
	var part := 1.0 if far <= MAX_MOVE * MAX_MOVE else MAX_MOVE / sqrt(far)
	var inv := part / _dt
	for i in n:
		var way := pos[i] - _old[i]
		vel[i] = way * inv
		pos[i] = _old[i] + way * part


## Alle Längen auf einmal: Zug läuft in einer Runde durchs ganze Kabel
func _solve_length() -> void:
	var m := _dir.size()
	var before := Vector3.ZERO
	var piv := 1.0
	var a := pos[0]
	var fa := free[0]
	for i in m:
		var b := pos[i + 1]
		var fb := free[i + 1]
		var d := b - a
		var l := d.length()
		d = d / l if l > 1e-6 else Vector3.RIGHT
		var off := -fa * before.dot(d) if i > 0 else 0.0
		var rhs := l - seg - SOFT * _sum[i]
		var q := fa + fb + SOFT
		if i > 0:
			var f := off / piv
			q -= f * off
			rhs -= f * _r[i - 1]
		_e[i] = off
		piv = maxf(q, 1e-7)
		_r[i] = rhs
		_lam[i] = piv
		_dir[i] = d
		before = d
		a = b
		fa = fb
	# Rückwärts einsetzen und gleich verschieben
	var x := 0.0
	for i in range(m - 1, -1, -1):
		var next := _e[i + 1] * x if i < m - 1 else 0.0
		x = (_r[i] - next) / _lam[i]
		_sum[i] += x
		var s := _dir[i] * x
		pos[i] += s * free[i]
		pos[i + 1] -= s * free[i + 1]


## Straffes Kabel: Newton-Schritt für Längen, stärkste Berührung je Stück und Reibung
## gemeinsam. Im Wechsel würden sie sich unter Zug nur langsam einigen, das Kabel
## dehnte sich und rutschte durch Pfosten. Je Stück zwei Unbekannte (Zug, Druck),
## gelöst als blockweise Dreiecksgleichungen. `_h` ist die Nachgiebigkeit je Punkt:
## Masse, dazu die Steifigkeit, die der Zug quer zum Kabel erzeugt (ohne sie
## schaukelt sich das Verfahren auf). Entlang der Oberfläche kommt der Widerstand
## der Reibung dazu; `_hn` ist der Rest, um den es entlang der Normalen `_nrm` weicher ist.
func _solve_tight() -> void:
	var m := _dir.size()
	var n := m + 1
	_rest.resize(n)
	_h.resize(n)
	for i in n:
		if free[i] <= 0.0:
			_h[i] = 0.0
			_rest[i] = Vector3.ZERO
			continue
		var mass := 1.0 / free[i]
		_rest[i] = (_pred[i] - pos[i]) * mass
		var side := 0.0
		if i > 0:
			side += maxf(0.0, _sum[i - 1])
		if i < m:
			side += maxf(0.0, _sum[i])
		_h[i] = mass + side / seg
	_hc.resize(n)
	_hc.fill(0.0)
	_hn.resize(n)
	_nrm.resize(n)
	_nrm.fill(Vector3.ZERO)
	_pick.resize(m)
	_pick.fill(-1)
	for k in hit_seg.size():
		var i := hit_seg[k]
		var t := hit_t[k]
		var nn := hit_n[k]
		var load := _hit_l[k]
		if load > 0.0:
			# Coulomb: Bremskraft höchstens GRIP mal Druck, entgegen dem Rutschen
			var slip := (pos[i] - _old[i]) * (1.0 - t) + (pos[i + 1] - _old[i + 1]) * t - hit_v[k] * _dt
			slip -= nn * nn.dot(slip)
			var c := GRIP * load / maxf(slip.length(), STICK)
			_hit_f[k] = -slip * c
			_rest[i] += _hit_f[k] * (1.0 - t)
			_rest[i + 1] += _hit_f[k] * t
			for e in 2:
				var ce := c * (t if e == 1 else 1.0 - t)
				if ce > _hc[i + e]:
					_nrm[i + e] = nn
				_hc[i + e] += ce
		else:
			_hit_f[k] = Vector3.ZERO
		var over := hit_d[k] - nn.dot(pos[i]) * (1.0 - t) - nn.dot(pos[i + 1]) * t
		if load <= 0.0 and over <= 0.0:
			continue
		var best := _pick[i]
		if best < 0 or load > _hit_l[best] or (load == _hit_l[best] and over > _over[i]):
			_pick[i] = k
			_over[i] = over
	for i in n:
		if free[i] <= 0.0:
			_hn[i] = 0.0
			continue
		var soft := 1.0 / _h[i]
		_h[i] = 1.0 / (_h[i] + _hc[i])
		_hn[i] = soft - _h[i]
		_rest[i] = _rest[i] * _h[i] + _nrm[i] * (_hn[i] * _nrm[i].dot(_rest[i]))
	_blk.resize(m * 9)
	var d0 := Vector3.ZERO
	var n0 := Vector3.ZERO
	var a0 := 0.0
	var b0 := 0.0
	var c0 := 0.0
	var r0 := 0.0
	var s0 := 0.0
	for i in m:
		var fa := _h[i]
		var fb := _h[i + 1]
		var d := pos[i + 1] - pos[i]
		var l := d.length()
		d = d / l if l > 1e-6 else Vector3.RIGHT
		_dir[i] = d
		var ea := _hn[i]
		var eb := _hn[i + 1]
		var ua := _nrm[i]
		var dua := d.dot(ua)
		var dub := d.dot(_nrm[i + 1])
		var ll := fa + fb + SOFT + ea * dua * dua + eb * dub * dub
		var lc := 0.0
		var cc := 1.0
		var nua := 0.0
		var r := l - seg + d.dot(_rest[i + 1] - _rest[i])
		var s := 0.0
		var na := Vector3.ZERO
		var nb := Vector3.ZERO
		var k := _pick[i]
		if k >= 0:
			var t := hit_t[k]
			na = hit_n[k] * (1.0 - t)
			nb = hit_n[k] * t
			nua = na.dot(ua)
			var nub := nb.dot(_nrm[i + 1])
			cc = na.length_squared() * fa + nb.length_squared() * fb + ea * nua * nua + eb * nub * nub + 1e-5
			lc = d.dot(na) * fa - d.dot(nb) * fb + ea * dua * nua - eb * dub * nub
			s = _over[i] - na.dot(_rest[i]) - nb.dot(_rest[i + 1])
		var o11 := 0.0
		var o12 := 0.0
		var o21 := 0.0
		var o22 := 0.0
		if i > 0:
			var d0u := d0.dot(ua) * ea
			var n0u := n0.dot(ua) * ea
			o11 = -d0.dot(d) * fa - d0u * dua
			o12 = -d0.dot(na) * fa - d0u * nua
			o21 = n0.dot(d) * fa + n0u * dua
			o22 = n0.dot(na) * fa + n0u * nua
			var p11 := a0 * o11 + b0 * o21
			var p21 := b0 * o11 + c0 * o21
			var p12 := a0 * o12 + b0 * o22
			var p22 := b0 * o12 + c0 * o22
			ll -= o11 * p11 + o21 * p21
			lc -= o11 * p12 + o21 * p22
			cc -= o12 * p12 + o22 * p22
			r -= p11 * r0 + p21 * s0
			s -= p12 * r0 + p22 * s0
		var det := ll * cc - lc * lc
		det = 1.0 / det if det > 1e-12 else 0.0
		a0 = cc * det
		b0 = -lc * det
		c0 = ll * det
		r0 = r
		s0 = s
		d0 = d
		n0 = nb
		var at := i * 9
		_blk[at] = a0
		_blk[at + 1] = b0
		_blk[at + 2] = c0
		_blk[at + 3] = r
		_blk[at + 4] = s
		_blk[at + 5] = o11
		_blk[at + 6] = o12
		_blk[at + 7] = o21
		_blk[at + 8] = o22
	for i in n:
		pos[i] += _rest[i]
	var x := 0.0
	var y := 0.0
	var top := MAX_FORCE * _dt * _dt / (KG_PER_M * seg)
	for i in range(m - 1, -1, -1):
		var at := i * 9
		var r := _blk[at + 3]
		var s := _blk[at + 4]
		if i < m - 1:
			var nx := at + 9
			r -= _blk[nx + 5] * x + _blk[nx + 6] * y
			s -= _blk[nx + 7] * x + _blk[nx + 8] * y
		x = _blk[at] * r + _blk[at + 1] * s
		y = _blk[at + 1] * r + _blk[at + 2] * s
		x = clampf(x, -top, top)
		y = clampf(y, -top, top)
		_sum[i] = x
		var ma := _dir[i] * x
		var mb := -ma
		var k := _pick[i]
		if k >= 0:
			_hit_l[k] = maxf(0.0, y)
			var push := hit_n[k] * _hit_l[k]
			ma += push * (1.0 - hit_t[k])
			mb += push * hit_t[k]
		pos[i] += ma * _h[i] + _nrm[i] * (_hn[i] * _nrm[i].dot(ma))
		pos[i + 1] += mb * _h[i + 1] + _nrm[i + 1] * (_hn[i + 1] * _nrm[i + 1].dot(mb))


## Biegesteife: Nachbarn zweier Stücke halten Abstand, damit nichts knickt
func _solve_bend() -> void:
	var want := seg * 2.0 * BEND
	var want2 := want * want
	for i in pos.size() - 2:
		var d := pos[i + 2] - pos[i]
		var l2 := d.length_squared()
		if l2 >= want2 or l2 < 1e-9:
			continue
		var l := sqrt(l2)
		var f := free[i] + free[i + 2] + 1e-6
		d *= (want - l) / l * BEND_FIRM / f
		pos[i] -= d * free[i]
		pos[i + 2] += d * free[i + 2]


## Berührungen: nie hindurch, und quer dazu bremst die Reibung
func _solve_hits() -> void:
	for k in hit_seg.size():
		var i := hit_seg[k]
		var t := hit_t[k]
		var fi := free[i] * (1.0 - t)
		var fj := free[i + 1] * t
		var f := fi * (1.0 - t) + fj * t
		if f < 1e-6:
			continue
		var n := hit_n[k]
		var c := pos[i] * (1.0 - t) + pos[i + 1] * t
		var was := _hit_l[k]
		var now := maxf(0.0, was + (hit_d[k] - n.dot(c)) / f)
		if now == 0.0 and was == 0.0:
			continue
		_hit_l[k] = now
		var move := n * (now - was)
		var slip := c - _old[i] * (1.0 - t) - _old[i + 1] * t - hit_v[k] * _dt
		slip -= n * n.dot(slip)
		var rub := (_hit_f[k] - slip / f).limit_length(GRIP * now)
		move += rub - _hit_f[k]
		_hit_f[k] = rub
		pos[i] += move * fi
		pos[i + 1] += move * fj


## Mit dem Druck des letzten Schritts anfangen, sonst müsste das straffe Kabel jede
## Stütze in jedem Schritt neu finden und zitterte. Je Stück bekommt ihn die
## Berührung, deren Richtung am besten passt.
func _warm() -> void:
	for i in _load.size():
		_load_at[i] = -1
	for k in hit_seg.size():
		var i := hit_seg[k]
		var fit := hit_n[k].dot(_load[i])
		if fit > 0.0 and (_load_at[i] < 0 or fit > _hit_l[_load_at[i]]):
			if _load_at[i] >= 0:
				_hit_l[_load_at[i]] = 0.0
			_hit_l[k] = fit
			_load_at[i] = k


## Druck je Stück für den nächsten Schritt merken
func _keep_load() -> void:
	_load.fill(Vector3.ZERO)
	for k in hit_seg.size():
		if _hit_l[k] > 0.0 and _hit_l[k] > _load[hit_seg[k]].length():
			_load[hit_seg[k]] = hit_n[k] * _hit_l[k]


## Letzter Durchgang des straffen Kabels: Was noch in einem Hindernis steckt, kommt heraus
func _push_out() -> void:
	for k in hit_seg.size():
		var i := hit_seg[k]
		var t := hit_t[k]
		var fi := free[i] * (1.0 - t)
		var fj := free[i + 1] * t
		var f := fi * (1.0 - t) + fj * t
		var over := hit_d[k] - hit_n[k].dot(pos[i]) * (1.0 - t) - hit_n[k].dot(pos[i + 1]) * t
		if over > 0.0 and f > 1e-6:
			pos[i] += hit_n[k] * (over / f * fi)
			pos[i + 1] += hit_n[k] * (over / f * fj)


## Höchste Geschwindigkeit eines Punkts (m/s)
func fastest() -> float:
	var top := 0.0
	for v in vel:
		top = maxf(top, v.length_squared())
	return sqrt(top)


## Größte Zugkraft im Kabel (N)
func strain() -> float:
	var top := 0.0
	for p in pull:
		top = maxf(top, p)
	return top


## Zugkraft am freien Ende (N): So stark zerrt das Kabel an Hand oder Dose. Was weiter hinten
## daran ruckt, zählt erst, wenn es hier ankommt.
func end_pull() -> float:
	return maxf(0.0, pull[pull.size() - 1])


## Umschließende Kiste aller Punkte
func bounds() -> AABB:
	var box := AABB(pos[0], Vector3.ZERO)
	for p in pos:
		box = box.expand(p)
	return box

