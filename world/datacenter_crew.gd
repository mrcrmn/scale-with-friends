class_name DatacenterCrew
extends Node3D
## Leute am Rechenzentrum, reine Kulisse wie die Bewohner der Stadt (Resident): Drei bauen in der
## Arbeitszeit, danach sitzt rund um die Uhr jemand im Leitstand vor den Bildschirmen. Wer wo ist, folgt
## aus Spieluhr und Baufortschritt; deshalb sehen es alle gleich, ohne dass etwas übertragen wird.

const SECONDS := 50.0             ## Echtsekunden je Spielstunde
const PACE := 1.15                ## m/s mit einem Karton in den Händen
const REST := 4.0                 ## s an jedem Ende des Wegs
const SEEN := 90.0
const HAIR := Color("5b4636")
## [Farbe, Größe, Helmfarbe]
const BUILDERS := [[Color("e8925b"), 1.04, Color("f2b632")], [Color("7fa8c9"), 0.94, Color("f2b632")], [Color("9bb67a"), 1.0, Color("f1ede4")]]
const OPERATOR := [Color("b79ad6"), [&"wear_glasses"], 0.96, Color("4a3b52")]
## Weg des Trägers vom Materiallager um den Zaunflügel der Einfahrt herum durchs Tor
const HAUL: PackedVector3Array = [Vector3(13.6, 0, 22.6), Vector3(9.4, 0, 22.6), Vector3(8.4, 0, 18.8), Vector3(1.4, 0, 17.6), Vector3(0.4, 0, 9.0)]
const DESK := Vector3(-14.0, 0.17, 12.2)       ## Stuhl im Leitstand

var center: Node3D                ## Datacenter
var _world: Node3D
var _inside: Node3D
var _builders: Array[Resident] = []
var _operator: Resident


func _init(building: Node3D, world: Node3D, inside: Node3D) -> void:
	name = "Leute"
	center = building
	_world = world
	_inside = inside


## Resident.step() setzt die Lage im Elternknoten, und der liegt hier schon am Gebäude: ohne weitere Verschiebung.
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and center.to_local(cam.global_position).length() < SEEN
	var at_work: bool = near and center.life.working()
	if at_work and _builders.is_empty():
		_hire()
	for i in _builders.size():
		var r := _builders[i]
		r.visible = at_work
		if at_work:
			r.step(delta, Transform3D.IDENTITY, builder_pose(i, _hours(), center.progress), _player(r))
	var on_duty: bool = near and center.is_open_for_business() and _inside.visible
	if on_duty and _operator == null:
		_operator = Resident.new([OPERATOR[0], OPERATOR[1], OPERATOR[2], OPERATOR[3]], 7, Color("c9563c"))
		add_child(_operator)
	if _operator:
		_operator.visible = on_duty
		if on_duty:
			_operator.step(delta, Transform3D.IDENTITY, {"at": DESK, "yaw": PI, "act": &"sit", "walk": 0.0}, _player(_operator))


func _hire() -> void:
	var hat: MeshInstance3D = center.helmet
	for i in BUILDERS.size():
		var b: Array = BUILDERS[i]
		var r := Resident.new([b[0], [], b[1], HAIR], 11 + i * 3, Color("b98a55"))
		add_child(r)
		var h := hat.duplicate() as MeshInstance3D
		ModelLib.paint(h, {"ind_yellow": Palette.mat(b[2])})
		r.model.pivot.add_child(h)
		_builders.append(r)


func _hours() -> float:
	return _world.day_night.clock.hours if _world else 12.0


func _player(r: Resident) -> Vector3:
	var blob: Blob = _world.local_blob if _world else null
	return blob.global_position if is_instance_valid(blob) and r.global_position.distance_to(blob.global_position) < 20.0 else Vector3.INF


## Haltung eines Bauarbeiters: 0 hämmert, wo gerade gebaut wird, 1 trägt Kartons hinein, 2 telefoniert am Baubüro.
static func builder_pose(who: int, hours: float, progress: float) -> Dictionary:
	match who:
		0:
			# Erst an der Baugrube, dann an der Außenwand, zuletzt am Trafo
			if progress < DatacenterPlan.STAGES[DatacenterPlan.STEEL]:
				return {"at": Vector3(-7.0, 0.0, 16.4), "yaw": PI, "act": &"tinker", "walk": 0.0}
			if progress < DatacenterPlan.STAGES[DatacenterPlan.YARD]:
				return {"at": Vector3(8.5, 0.0, 17.0), "yaw": PI, "act": &"tinker", "walk": 0.0}
			return {"at": Vector3(-22.6, 0.0, 4.6), "yaw": -PI * 0.5, "act": &"tinker", "walk": 0.0}
		1:
			return haul(hours * SECONDS)
	return {"at": Vector3(27.2, 0.0, 21.4), "yaw": 0.5, "act": &"phone", "walk": 0.0}


## Hin und her auf dem Trageweg, mit einer Pause an jedem Ende.
static func haul(seconds: float) -> Dictionary:
	var length := Errands.length_of(HAUL)
	var one := length / PACE + REST
	var t := fposmod(seconds, one * 2.0)
	var back := t >= one
	var s := minf(fposmod(t, one) * PACE, length)
	var here := Errands.along(HAUL, length - s if back else s)
	var resting := s >= length
	return {"at": here.at, "yaw": float(here.heading) + (PI if back else 0.0), "act": &"carry", "walk": 0.0 if resting else 1.0}
