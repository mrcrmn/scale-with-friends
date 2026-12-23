class_name PoolView
extends Node3D
## Billardtisch in der Welt: Modell, rollende Kugeln, Queues, Lampe, Klänge und die Figuren der Bots.
## Ein einzelner Node mit Ursprung am Boden in der Mitte, lange Seite entlang X; samt Laufweg braucht
## er 5,0 × 4,0 m. Zeigt nur, was PoolSync weiß; Kamera und Eingabe des eigenen Spielers: PoolPlayer.

const FILE := "pool.glb"
const CLOTH := 0.78                       ## Höhe des Tuchs
const RAIL := 0.834                       ## Oberkante der Bande
const OUT := Vector2(1.19, 0.69)          ## halbe Außenmaße
const TRAY := Vector3(-0.365, 0.58, 0.612)     ## erste Kugel in der Rinne, die anderen daneben
const TRAY_GAP := PoolTable.R * 2.02      ## Abstand der Kugeln darin
const TRAY_SLOTS := 15                    ## so viele passen hinein
const NAMES := {PoolTable.SHORT: "quick pool", PoolTable.EIGHT: "8-ball", PoolTable.NINE: "9-ball"}
const RING := 0.6                         ## so weit vor der Bande gehen die Spieler
const BESIDE := 0.5                       ## … und so weit links neben dem Queue
const LAMP_Y := 1.7                       ## Unterkante der Schirme
const CHAIN := 0.3                        ## Länge eines Kettenstücks
const CUE := 1.4                          ## Länge des Queues
const TIP_GAP := 0.012                    ## Luft zwischen Spitze und Weißer
const BRIDGE := 0.33                      ## so weit hinter der Weißen liegt die linke Hand unter dem Queue
const PULL := 0.26                        ## so weit holt man bei voller Stärke aus (m)
const FOLLOW := 0.13                      ## so weit fährt der Queue nach dem Stoß nach
const LIFT_S := 0.45                      ## vom Tisch in die Hände
const EASE_S := 0.25                      ## so schnell rutschen Kugeln an die Stelle des Hosts
const DROP_S := 0.28
const FAR := 28.0                         ## weiter weg rechnet niemand Klänge und Hände

var sync: PoolSync
var player: PoolPlayer                    ## Bedienung für den eigenen Blob
var balls: Array[MeshInstance3D] = []
var cues: Array[MeshInstance3D] = []      ## je Seite einer
var lamp: Node3D
var arms: PoolArms

var _seen := PackedVector2Array()         ## wo jede Kugel zuletzt zu sehen war
var _slide := PackedVector2Array()        ## Rest der Korrektur, läuft gegen null
var _fall := PackedFloat32Array()         ## s, seit die Kugel in die Tasche ging; < 0 = liegt auf dem Tisch
var _tray: Array[int] = []
var _dealt := &""                         ## Spielart, deren Kugeln gerade daliegen
var _lift := [0.0, 0.0]
var _angle := 0.0                         ## geglättete Zielrichtung
var _pull := 0.0
var _rise := 0.11
var _hit_t := INF                         ## s seit dem letzten Stoß
var _hit_at := Transform3D()              ## Queue im Moment des Stoßes
var _hit_side := 0
var _hit_by := 0                          ## wer gestoßen hat
var _hit_white := Vector2.ZERO            ## wo die Weiße dabei lag
var _ceiling := 0.0


func _init(s: PoolSync, ceiling: float) -> void:
	sync = s
	_ceiling = ceiling
	name = "PoolTable"


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ModelShelf.take(FILE, &"pool_tisch"))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(OUT.x * 2.0, RAIL, OUT.y * 2.0)
	shape.shape = box
	shape.position.y = RAIL * 0.5
	body.add_child(shape)
	add_child(body)
	_deal()
	for side in PoolRules.SIDES:
		var c := ModelShelf.take(FILE, &"pool_queue")
		add_child(c)
		cues.append(c)
		c.transform = resting(side)
	_build_lamp()
	arms = PoolArms.new(self)
	add_child(arms)
	player = PoolPlayer.new(self)
	add_child(player)


## Modell einer Kugel: Die Weiße ist überall gleich, 8-Ball und 9-Ball spielt man mit den bunten.
static func ball_model(kind: StringName, ball: int) -> StringName:
	return StringName(("pool_kugel_%d" if ball == PoolTable.WHITE or kind == PoolTable.SHORT else "pool_bunt_%d") % ball)


## Kugeln der Spielart hinlegen, die gerade auf dem Tisch ist.
func _deal() -> void:
	var table := sync.game.table
	var swapped := _dealt != &""
	_dealt = table.game
	for b in balls:
		b.queue_free()
	balls.clear()
	_tray.clear()
	for i in table.count:
		var b := ModelShelf.take(FILE, ball_model(table.game, i))
		b.basis = Basis.from_euler(Vector3(i * 1.7, i * 2.3, i * 0.9))
		add_child(b)
		balls.append(b)
	_seen = table.pos.duplicate()
	_slide.resize(table.count)
	_slide.fill(Vector2.ZERO)
	_fall.resize(table.count)
	for i in table.count:
		_fall[i] = 100.0 if table.down[i] == 1 else -1.0
	if swapped:
		Sfx.play("pool_drop", to_global(on_cloth(PoolTable.RACK)), -4.0)


## Drei Schirme an Ketten. Das Licht sitzt etwas höher als die Birnen, so wird das Tuch gleichmäßiger hell.
func _build_lamp() -> void:
	lamp = Node3D.new()
	lamp.name = "Lampe"
	lamp.position.y = LAMP_Y
	add_child(lamp)
	var shades := ModelShelf.take(FILE, &"pool_lampe")
	shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(shades)
	var top := (_ceiling if _ceiling > 0.0 else 2.62) - LAMP_Y
	var from := 0.37
	var pieces := maxi(roundi((top - from) / CHAIN), 1)
	for sx: float in [-1.0, 1.0]:
		for k in pieces:
			var c := ModelShelf.take(FILE, &"pool_kette")
			c.scale.y = (top - from) / (pieces * CHAIN)
			c.position = Vector3(sx * 0.55, from + k * CHAIN * c.scale.y, 0.0)
			lamp.add_child(c)
	if _ceiling <= 0.0:
		_build_frame(top + LAMP_Y)
	if Args.is_headless():
		return
	var light := SpotLight3D.new()
	light.position.y = 0.32
	light.rotation.x = -PI * 0.5
	light.light_color = Color("ffdca6")
	light.light_energy = 3.2
	light.spot_range = 3.4
	light.spot_angle = 58.0
	light.spot_angle_attenuation = 0.6
	light.spot_attenuation = 0.6
	light.shadow_enabled = true
	light.shadow_bias = 0.02
	light.distance_fade_enabled = true
	light.distance_fade_begin = 22.0
	light.distance_fade_length = 8.0
	lamp.add_child(light)


## Ohne Decke (--pool): Balken auf zwei Pfosten.
func _build_frame(top: float) -> void:
	var wood := Color("6f4a34")
	lamp.add_child(Shapes.at(Shapes.box(Vector3(5.1, 0.12, 0.12), wood, 0.02), Vector3(0, top + 0.05 - LAMP_Y, 0)))
	for sx: float in [-1.0, 1.0]:
		Shapes.static_box(self, Vector3(0.12, top + 1.0, 0.12), Vector3(sx * 2.45, (top - 1.0) * 0.5, 0), wood, 0.02)


# --- Plätze -------------------------------------------------------------------------------------

## Stelle auf dem Tuch in Koordinaten des Tischs.
static func on_cloth(p: Vector2, up := PoolTable.R) -> Vector3:
	return Vector3(p.x, CLOTH + up, p.y)


static func way(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


## Platz eines Spielers, der von der Weißen aus in diese Richtung stößt: auf dem Laufweg um den Tisch,
## links neben dem Queue, damit der rechte Arm Platz hat.
static func stand(ball: Vector2, angle: float) -> Vector2:
	var d := -Vector2.from_angle(angle)
	var half := OUT + Vector2(RING, RING)
	var from := (ball + Vector2(-d.y, d.x) * BESIDE).clamp(-half * 0.98, half * 0.98)
	var tx := INF if is_zero_approx(d.x) else (signf(d.x) * half.x - from.x) / d.x
	var ty := INF if is_zero_approx(d.y) else (signf(d.y) * half.y - from.y) / d.y
	return round_corner(from + d * minf(tx, ty))


## Ecken des Laufwegs abrunden, sonst steht man dort zu weit weg.
static func round_corner(p: Vector2) -> Vector2:
	var over := p.abs() - OUT
	if over.x <= 0.0 or over.y <= 0.0:
		return p
	return (OUT + over.normalized() * RING) * p.sign()


## Nächster Schritt auf dem Laufweg von from nach to, auf dem kürzeren Weg um den Tisch.
static func walk(from: Vector2, to: Vector2) -> Vector2:
	var half := OUT + Vector2(RING, RING)
	var a := (from / half).angle()
	var turn := angle_difference(a, (to / half).angle())
	if absf(turn) < 0.16:
		return to
	return on_ring(a + clampf(turn, -0.2, 0.2))


## Punkt auf dem Laufweg; a zählt auf dem Kreis, zu dem das Rechteck gestaucht ist.
static func on_ring(a: float) -> Vector2:
	var half := OUT + Vector2(RING, RING)
	var d := Vector2.from_angle(a) * half
	return round_corner(d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001)))


## Queue in den Haltern hinten am Tisch, die beiden zeigen in entgegengesetzte Richtungen.
static func resting(side: int) -> Transform3D:
	var sx := -1.0 if side == 0 else 1.0
	return Transform3D(_along(Vector3(-sx, 0.0, 0.0)), Vector3(sx * CUE * 0.5, 0.552 + side * 0.085, -0.598))


## Achsen mit +Z entlang d.
static func _along(d: Vector3) -> Basis:
	return Basis.looking_at(-d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)


## Queue hinter der Weißen. pull: ausgeholt (m), rise: Steigung nach hinten (rise_for).
static func cue_at(ball: Vector2, angle: float, pull: float, rise: float) -> Transform3D:
	var back := -way(angle)
	var dir := (back + Vector3.UP * rise).normalized()
	return Transform3D(_along(dir), on_cloth(ball) + dir * (PoolTable.R + TIP_GAP + pull))


## So steil muss der Queue stehen, damit er mit der Hand darunter über Bande und Kugeln passt.
static func rise_for(table: PoolTable, angle: float) -> float:
	var ball := table.pos[PoolTable.WHITE]
	var back := -Vector2.from_angle(angle)
	var tx := INF if is_zero_approx(back.x) else (signf(back.x) * PoolTable.HALF.x - ball.x) / back.x
	var ty := INF if is_zero_approx(back.y) else (signf(back.y) * PoolTable.HALF.y - ball.y) / back.y
	var rail := maxf(minf(tx, ty), 0.0)
	var rise := maxf(0.11, 0.04 / maxf(rail, 0.05))
	rise = maxf(rise, lerpf(0.27, 0.11, smoothstep(BRIDGE - 0.03, BRIDGE + 0.12, rail)))
	for i in range(1, table.count):
		if table.down[i] == 1:
			continue
		var d := table.pos[i] - ball
		var along := d.dot(back)
		if along > 0.0 and absf(d.cross(back)) < PoolTable.R + 0.02:
			rise = maxf(rise, 0.062 / maxf(along - PoolTable.R, 0.04))
	return minf(rise, 0.75)


# --- Bild ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_show_balls(delta)
	_show_cues(delta)


func _show_balls(delta: float) -> void:
	var table := sync.game.table
	if table.game != _dealt:
		_deal()
	for i in table.count:
		_slide[i] *= exp(-delta / EASE_S * 3.0)
		var node := balls[i]
		if table.down[i] == 1:
			_show_fallen(i, delta)
			continue
		if _fall[i] >= 0.0:            # wieder da: neue Partie oder Weiße auf dem Startpunkt
			_fall[i] = -1.0
			_tray.erase(i)
			_seen[i] = table.pos[i]
			_slide[i] = Vector2.ZERO
			node.visible = true
		var p := table.shown(i) + _slide[i]
		var moved := p - _seen[i]
		if moved.length_squared() > 1e-10 and moved.length() < 0.6:
			node.basis = Basis(Vector3(moved.y, 0.0, -moved.x).normalized(), moved.length() / PoolTable.R) * node.basis
			node.basis = node.basis.orthonormalized()
		_seen[i] = p
		node.position = on_cloth(p)


## Kugel kippt in die Tasche und liegt kurz darauf in der Rinne; die Weiße kommt gleich zurück.
func _show_fallen(i: int, delta: float) -> void:
	var node := balls[i]
	if _fall[i] < 0.0:
		_fall[i] = 0.0
	_fall[i] += delta
	if _fall[i] < DROP_S:
		var to := _nearest_pocket(_seen[i])
		var t := _fall[i] / DROP_S
		node.position = on_cloth(_seen[i].lerp(to, minf(t * 1.6, 1.0)), PoolTable.R - 0.16 * t * t)
		node.rotate_z(delta * 9.0)
		return
	if i == PoolTable.WHITE:
		node.visible = false
		return
	if i not in _tray:
		_tray.append(i)
	var slot := _tray.find(i)
	var roll := clampf((_fall[i] - DROP_S - 0.12) / 0.46, 0.0, 1.0)     # so lange poltert pool_drop.wav
	var way := (TRAY_SLOTS - 1 - slot) * TRAY_GAP                          # vom rechten Ende der Rinne her
	node.visible = roll > 0.0
	node.position = TRAY + Vector3(slot * TRAY_GAP + (1.0 - roll) * way, 0.0, 0.0)
	if roll > 0.0 and roll < 1.0:
		node.rotate_z(delta * way / 0.46 / PoolTable.R)


static func _nearest_pocket(p: Vector2) -> Vector2:
	var best := PoolTable.pockets()[0]
	for q in PoolTable.pockets():
		if p.distance_to(q) < p.distance_to(best):
			best = q
	return best


## Kugeln liegen gleich woanders (Stand vom Host, neuer Aufbau): sichtbar dorthin rutschen lassen.
func settle_to(table: PoolTable) -> void:
	if table.game != _dealt:
		return                             # andere Spielart: _show_balls legt die Kugeln neu hin
	for i in table.count:
		if table.down[i] == 0 and _fall[i] < 0.0:
			var off := _seen[i] - table.shown(i)
			_slide[i] = off if off.length() < 0.35 else Vector2.ZERO
		elif table.down[i] == 1 and _fall[i] < 0.0 and not sync.game.rolling:
			_fall[i] = 0.0


## Klänge und Funken des letzten Schritts.
func hear(hits: Array[Array]) -> void:
	if hits.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(global_position) > FAR:
		return
	var said := 0
	for h in hits:
		var speed: float = h[3]
		var at := to_global(on_cloth(h[4]))
		var loud := sqrt(clampf(speed / 4.5, 0.0, 1.0))
		match int(h[0]):
			PoolTable.Hit.BALL:
				if speed > 0.03 and said < 4:
					said += 1
					Sfx.play("pool_crack" if speed > 2.4 else "pool_click", at, lerpf(-26.0, 2.0, loud), lerpf(0.94, 1.06, loud))
			PoolTable.Hit.RAIL:
				if speed > 0.08:
					Sfx.play("pool_rail", at, lerpf(-24.0, -2.0, loud), lerpf(0.85, 1.1, loud))
			PoolTable.Hit.POCKET:
				Sfx.play("pool_drop", at, lerpf(-7.0, 1.0, loud), 1.0 if int(h[1]) != PoolTable.WHITE else 0.8)


# --- Queue --------------------------------------------------------------------------------------

## Gerade wurde gestoßen: Der Queue fährt durch.
func strike() -> void:
	_hit_t = 0.0
	_hit_by = sync.game.current()
	_hit_white = sync.game.table.pos[PoolTable.WHITE]
	_hit_side = maxi(sync.game.side_of(_hit_by), 0)
	_hit_at = cues[_hit_side].transform
	var power := _power_of_shot()
	Sfx.play("pool_cue", to_global(on_cloth(sync.game.table.pos[PoolTable.WHITE])), lerpf(-14.0, 1.0, power), lerpf(0.9, 1.12, power))


func _power_of_shot() -> float:
	return clampf(sync.game.table.vel[PoolTable.WHITE].length() / PoolTable.SPEED_MAX, 0.0, 1.0)


## Wer gerade am Queue steht (0 = niemand) und wie weit er ihn in den Händen hat.
func shooter() -> int:
	var game := sync.game
	return game.current() if game.playing() and not game.rolling and sync.aims.has(game.current()) else 0


func _show_cues(delta: float) -> void:
	_hit_t += delta
	var who := shooter()
	var side := sync.game.side_of(who) if who != 0 else -1
	if who != 0:
		var a: Array = sync.aims[who]
		var fresh: bool = _lift[side] <= 0.0
		var follow := 1.0 if fresh or who == sync.me() else 1.0 - exp(-delta * 12.0)
		_angle = lerp_angle(_angle, a[0], follow)
		_pull = lerpf(_pull, a[1], follow)
		var rise := rise_for(sync.game.table, _angle)
		_rise = rise if fresh else lerpf(_rise, rise, 1.0 - exp(-delta * 14.0))
	for i in cues.size():
		var striking := i == _hit_side and _hit_t < 0.5
		var held := striking or i == side and _in_place(who, _lift[i] > 0.5)
		_lift[i] = move_toward(_lift[i], 1.0 if held else 0.0, delta / LIFT_S)
		if striking and i != side:
			# Schnell durch die Stelle, an der die Weiße lag, dann stehen bleiben
			var t := 1.0 - pow(1.0 - clampf(_hit_t / 0.13, 0.0, 1.0), 2.0)
			var from := _hit_at
			var dir := from.basis.z.normalized()
			var gone := (from.origin - _hit_ball()).dot(dir) - PoolTable.R
			cues[i].transform = from.translated(-dir * (maxf(gone, 0.0) + FOLLOW) * t)
			_lift[i] = 1.0
			continue
		var rest := resting(i)
		if i == side:
			cues[i].transform = rest.interpolate_with(cue_at(sync.game.table.pos[PoolTable.WHITE], _angle, _pull * PULL, _rise), smoothstep(0.0, 1.0, _lift[i]))
		elif _lift[i] > 0.0:
			cues[i].transform = cues[i].transform.interpolate_with(rest, 1.0 - exp(-delta * 9.0))
		else:
			cues[i].transform = rest


## Höhe der Kamera von oben: unter der Decke, falls es eine gibt.
func top_height() -> float:
	return minf(2.95, _ceiling - 0.15) if _ceiling > 0.0 else 2.95


## Steigung des Queues, geglättet.
func rise() -> float:
	return _rise


## Mitte der Weißen, auf die der Queue zeigt (nach dem Stoß: wo sie lag), in Koordinaten des Tischs.
func white() -> Vector3:
	return _hit_ball() if _hit_t < 0.5 else on_cloth(sync.game.table.pos[PoolTable.WHITE])


func _hit_ball() -> Vector3:
	return on_cloth(_hit_white)


## Steht der Spieler schon so, dass er den Queue greifen kann? Wer ausholt, hat ihn auf jeden Fall.
func _in_place(who: int, has_it: bool) -> bool:
	var visual := arms.visual_of(who)
	if visual == null or _pull > 0.02:
		return true
	var at := to_local(visual.global_position)
	var goal := stand(sync.game.table.pos[PoolTable.WHITE], _angle)
	return Vector2(at.x, at.z).distance_to(goal) < (1.3 if has_it else 0.6)


## Richtung, in die gerade gezielt wird (geglättet).
func aim_angle() -> float:
	return _angle


## Wie weit der Queue dieser Seite in den Händen liegt (0..1).
func lifted(side: int) -> float:
	return smoothstep(0.0, 1.0, _lift[side]) if side == _holding_side() else 0.0


func _holding_side() -> int:
	if _hit_t < 0.5:
		return _hit_side
	var who := shooter()
	return sync.game.side_of(who) if who != 0 else -1


## Spieler, der den Queue gerade hält, auch noch kurz nach dem Stoß. 0 = niemand.
func holder() -> int:
	if _hit_t < 0.5:
		return _hit_by
	return shooter()


# --- Mitmachen ----------------------------------------------------------------------------------

func interaction_prompt(blob: Node) -> String:
	if blob.get("carried") or player.is_on():
		return ""
	var game := sync.game
	var what := tr(NAMES[game.table.game])
	var other := tr(" · F: Switch to %s") % tr(NAMES[game.next_game()]) if sync.may_choose(sync.me()) else ""
	if not game.match_state.has(sync.me()):
		if game.playing() or game.humans().size() >= game.match_state.max_players:
			return ""
		return tr("E: Play %s") % what + other
	if game.playing():
		return tr("E: Back to the table · X: Give up")
	var line := tr("E: Break %s · X: Leave")
	if game.over():
		line = tr("E: Rematch in %s · X: Leave")
	elif game.humans().size() == 1:
		line = tr("E: Break %s against a regular · X: Leave")
	return line % what + other


func interact(blob: Node) -> void:
	if not (blob is Blob and (blob as Blob).local) or blob.get("carried"):
		return
	var game := sync.game
	if not game.match_state.has(sync.me()):
		if not game.playing():
			sync.join()
			Sfx.play("pool_chalk", global_position + Vector3.UP * CLOTH, -4.0)
	elif game.playing():
		player.enter(blob)
	else:
		sync.start()


## F am Tisch: nächste Spielart. false = hier gibt es gerade nichts zu wechseln.
func swap(blob: Node) -> bool:
	if not (blob is Blob and (blob as Blob).local) or player.is_on() or not sync.may_choose(sync.me()):
		return false
	sync.choose(sync.game.next_game())
	return true


func inspect(blob: Node) -> void:
	if blob is Blob and (blob as Blob).local and sync.game.match_state.has(sync.me()):
		sync.leave()
		Sfx.play("ui_close", null, -8.0)
