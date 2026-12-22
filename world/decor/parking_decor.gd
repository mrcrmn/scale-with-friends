class_name ParkingDecor
extends DecorSet
## Parkplätze an Hallen und Höfen: gemalte Linien, Schrift auf dem Boden und stehende Autos aus dem Verkehr
## (gleiche Netze und Lacke, TrafficVisual und CarPaint). Was wo steht, rechnet ParkingPlan.

const LINE := 0.1
const LIFT := 0.012               ## wie die übrigen Hofmarkierungen knapp über dem Belag
const NOTE_SIGHT := 45.0
const FAR := 240.0

var spots: DecorSpots
var plan: ParkingPlan


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	plan = ParkingPlan.new(spots)
	var paint := GroundLook.new().marks
	for row in plan.rows:
		_lines(row, paint)
	for note in plan.notes:
		_note(note)
	for car in plan.cars:
		_car(car)


func _lines(row: Dictionary, paint: Material) -> void:
	var g := GroundMesh.new()
	var side: Vector2 = row.side
	var out: Vector2 = row.out
	var at: Vector2 = row.at
	for i in int(row.count) + 1:
		var a := at + side * i * ParkingPlan.BAY.x
		_stroke(g, a, a + out * ParkingPlan.BAY.y, side)
	_stroke(g, at, at + side * int(row.count) * ParkingPlan.BAY.x, out)
	var mi := g.instance(paint, "Stellplaetze")
	mi.visibility_range_end = FAR
	add_child(mi)


## Ein Strich von a nach b, across = quer dazu.
func _stroke(g: GroundMesh, a: Vector2, b: Vector2, across: Vector2) -> void:
	var w := across * LINE * 0.5
	var corners := PackedVector3Array()
	var pts: Array[Vector2] = [a - w, a + w, b + w, b - w]
	# Umlaufsinn von oben gesehen immer gleich, sonst zeigt die Fläche nach unten
	if (b - a).cross(across) > 0.0:
		pts = [a + w, a - w, b - w, b + w]
	for p in pts:
		corners.append(Vector3(p.x, spots.layout.height(p.x, p.y) + LIFT, p.y))
	var worn := 0.35 + 0.35 * fposmod(a.x * 0.37 + a.y * 0.61, 1.0)
	g.mark(RoadWear.LINE, corners, Vector2(LINE, a.distance_to(b)) * 0.5, Vector3(1.0, fposmod(a.x * 0.37, 1.0), worn), (corners[1] - corners[0]).normalized())


func _note(note: Dictionary) -> void:
	var l := Shapes.label(tr(note.text), 96, Palette.ROAD_LINE)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visibility_range_end = NOTE_SIGHT
	var font := l.font if l.font else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	l.pixel_size *= minf(1.0, (ParkingPlan.BAY.x - 0.6) / wide)
	l.transform = note.xf
	l.position.y += LIFT
	add_child(l)


func _car(car: Dictionary) -> void:
	var data: CarData = car.data
	var look := CarLooks.look(car.type, car.seed)
	var node := Node3D.new()
	node.name = "Parkend_%s" % data.id
	node.transform = car.xf
	add_child(node, true)
	var near := _part(node, TrafficVisual.mesh(data, "Near"), data, look)
	near.visibility_range_end = TrafficVisual.NEAR
	near.visibility_range_end_margin = TrafficVisual.MARGIN
	var far := _part(node, TrafficVisual.mesh(data, "Far"), data, look)
	far.visibility_range_begin = TrafficVisual.NEAR
	far.visibility_range_begin_margin = TrafficVisual.MARGIN
	far.visibility_range_end = FAR
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var left := i % 2 == 0
		var w := _part(node, TrafficVisual.wheel(look.rim), data, look)
		w.visibility_range_end = TrafficVisual.NEAR
		w.visibility_range_end_margin = TrafficVisual.MARGIN
		var turn := Basis(Vector3.UP, PI if left else 0.0) * Basis(Vector3.RIGHT, i * 1.3)
		w.transform = Transform3D(turn.scaled_local(Vector3(data.wheel_half, data.wheel_radius, data.wheel_radius)),
			Vector3(-data.wheel_x if left else data.wheel_x, data.wheel_radius, data.front_z if i < 2 else data.rear_z))
	node.add_child(CarText.new(data, look))
	# Kasten bis zur Gürtellinie, darüber die schmalere Kabine (wie TrafficVisual.make_body)
	var mid := (data.span.x + data.span.y) * 0.5
	var belt := data.height if data.height > 2.3 or data.driverless else data.zones.z + data.zones.w
	block(node.transform * Transform3D(Basis(), Vector3(0, (belt + 0.15) * 0.5, mid)), Vector3(data.width, belt - 0.15, data.length()))
	if belt < data.height:
		var top := data.height - belt
		block(node.transform * Transform3D(Basis(), Vector3(0, belt + top * 0.5, data.seats[0].z + 0.35)), Vector3(data.width * 0.8, top, 1.9))


func _part(node: Node3D, mesh: Mesh, data: CarData, look: CarLook) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	CarPaint.apply(mi, data, look)
	CarPaint.set_lamps(mi, Vector4.ZERO)
	node.add_child(mi)
	return mi
