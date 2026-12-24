class_name CurlChair
extends StaticBody3D
## Ein Bürostuhl auf der Bahn: Fußkreuz, Sitz und was vom letzten Schreibtisch noch darauf liegt. Folgt
## der Rechnung von ChairSheet; der Sitz hinkt der Drehung nach und wippt bei Stößen.

const SEAT := 0.47                             ## Höhe der Sitzfläche
const CARGO := 6
const BOXES: Array[String] = ["PERSONAL ITEMS", "9 YEARS OF MUGS", "MISC. EQUITY", "CABLES (KEEP)"]
const SCREENS: Array[String] = ["ACCESS\nREVOKED", "UPDATING\n99 %", "404\nTEAM", ":("]
const PLATES: Array[String] = ["MVP", "BEST\nPIVOT", "#1 INTERN"]

var side := 0
var heavy := false
var gone := &""                                ## Anteil am Spiel vorbei: wie ChairSheet.Chair.out
var lean := Jiggle.new(150.0, 7.0)
var _model: MeshInstance3D
var _top: Node3D
var _late := 0.0                               ## Drehung des Sitzes hinter dem Fußkreuz her
var _t := 0.0                                  ## s seit dem Verschwinden


## seeded würfelt die Ladung, auf jedem Rechner gleich. Altstühle sind leer.
func _init(place: GamePlace, team: int, chief: bool, seeded := 0) -> void:
	side = team
	heavy = chief and team < 2
	collision_layer = SolidBuilder.LAYER
	collision_mask = 0
	var id := ("Boss%d" if heavy else "Chair%d") % team
	_model = place.take(StringName(id))
	add_child(_model)
	_top = _model.get_node(id + "Top")
	if team < 2:
		_load_up(place, posmod(seeded, CARGO), posmod(seeded / 7, 97))
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = ChairSheet.R
	shape.height = 1.0
	col.shape = shape
	col.position.y = 0.5
	add_child(col)


func _load_up(place: GamePlace, what: int, which: int) -> void:
	var cargo := place.take(StringName("Cargo%d" % what))
	cargo.position = Vector3(0, SEAT, 0.02)
	_top.add_child(cargo)
	match what:
		0:
			GamePlace.write(cargo, "box", Fmt.t(BOXES[which % BOXES.size()]), &"bold", Palette.INK, 14.0)
		1:
			GamePlace.write(cargo, "screen", Fmt.t(SCREENS[which % SCREENS.size()]), &"mono", UiKit.NEON, 14.0).shaded = false
		3:
			GamePlace.write(cargo, "plate", Fmt.t(PLATES[which % PLATES.size()]), &"bold", Palette.INK, 9.0)


## Stoß aus dieser Richtung (Bahnkoordinaten).
func bump(way: Vector2, speed: float) -> void:
	lean.kick(Vector3(-way.y, 0.0, -way.x) * minf(speed * 1.7, 5.0))


## An diese Stelle der Bahn stellen; delta 0 = ohne Nachwippen.
func follow(at: Vector3, turn: float, delta: float) -> void:
	position = at
	var before := _model.rotation.y
	_model.rotation.y = -turn
	if delta <= 0.0:
		_late = 0.0
		_top.basis = Basis()
		reset_physics_interpolation()
		return
	_late = clampf(_late + angle_difference(-turn, before), -0.7, 0.7) * exp(-delta * 3.0)
	var tilt := lean.step(delta)
	_top.basis = Basis(Vector3.UP, _late) * Basis.from_euler(Vector3(tilt.x, 0.0, tilt.z).limit_length(0.35))


## Hinten hinaus durch den Vorhang in den Container: Er rollt weiter, kippt und ist weg. true = fertig.
func tumble(delta: float) -> bool:
	_t += delta
	position.z -= 2.6 * delta
	if _t > 0.32:
		position.y -= 3.2 * (_t - 0.32) * delta * 4.0
		_model.rotation.x = -minf((_t - 0.32) * 3.2, 1.5)
	return _t > 0.85


## Vor der Linie liegen geblieben: verpufft. true = fertig.
func puff(delta: float) -> bool:
	_t += delta
	var k := clampf((_t - 0.5) / 0.35, 0.0, 1.0)
	_model.scale = Vector3.ONE * maxf(1.0 - k * k, 0.01)
	return k >= 1.0
