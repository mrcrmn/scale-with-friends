class_name CityPerson
extends RefCounted
## Ein Blob im Stadtbild (nur Optik): wartet auf den Bus, macht Musik, spielt Schach, schaukelt oder
## steht im Loch. Das Modell entsteht erst, wenn jemand in der Nähe ist (CityDecor).
## Größe unter den Spielern, Farben gedeckt, damit man sie nicht verwechselt.

const SIZE := 1.12
const TILT := 0.38               ## Gitarrenhals steigt nach links an (rad)
const NO_SHADOW: Array[String] = ["Eye", "Lid", "Pupil", "Brow", "Mouth", "Arm", "Foot"]
const LOOKS := {
	&"wait": {"color": Color("a7b8c4"), "hat": &"headset", "mood": BlobMood.Mood.HAPPY},
	&"sit": {"color": Color("d8b48a"), "hat": &"beanie", "mood": BlobMood.Mood.DIZZY},
	&"music": {"color": Color("c98f7a"), "hat": &"beanie", "mood": BlobMood.Mood.JOY},
	&"chess": {"color": Color("9fb59a"), "hat": &"", "mood": BlobMood.Mood.STRAIN},
	&"kid": {"color": Color("e0a6bd"), "hat": &"propeller", "mood": BlobMood.Mood.JOY, "size": 0.72},
	&"digger": {"color": Color("d9a441"), "hat": &"", "mood": BlobMood.Mood.HAPPY, "helmet": true},
}

var role: StringName
var xf := Transform3D()
var model: BlobModel
var _mood: BlobMood
var _t := 0.0
var _extra: Array[Node3D] = []
var _spot: TalkSpot


func _init(what: StringName, at: Transform3D, index: int, spot: TalkSpot = null) -> void:
	role = what
	xf = at
	_spot = spot
	_t = index * 1.37


func enter(parent: Node3D) -> void:
	var look: Dictionary = LOOKS[role]
	model = BlobModel.new(look.color, look.hat)
	model.name = "Blob_" + role
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(model)
	model.transform = xf.scaled_local(Vector3.ONE * float(look.get("size", SIZE)))
	_mood = BlobMood.new(int(_t * 100.0) + 3)
	if look.get("helmet", false):
		var h := HatData.new()
		h.id = &"helmet"
		h.shape = &"cap"
		h.color = Color("f0a93c")
		h.accent = Color("f1f0ea")
		model.wear(h)
	if role == &"music":
		var guitar := MeshInstance3D.new()
		guitar.mesh = CityBake.model("city_decor.glb", &"gitarre")
		guitar.transform = Transform3D(Basis(Vector3.BACK, PI - TILT), Vector3(0.10, 0.45, -0.47)).scaled_local(Vector3.ONE * 0.92)
		model.pivot.add_child(guitar)
		_extra.append(guitar)
	# Gesicht, Arme und Füße liegen im Schatten des Körpers: je Schattenstufe gespart, ohne dass etwas fehlt
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if NO_SHADOW.any(func(part: String) -> bool: return mi.name.begins_with(part)):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func leave() -> void:
	model.queue_free()
	model = null
	_extra.clear()


func step(delta: float, swings: Array[Node3D]) -> void:
	_t += delta
	_mood.step(delta, LOOKS[role].mood)
	model.set_face(_mood)
	var body := model.pivot
	if _spot and role in [&"wait", &"music", &"digger"]:      # wer steht, dreht sich im Gespräch um
		var way := angle_difference(model.rotation.y, _spot.facing(xf.basis.get_euler().y))
		if absf(way) > 0.002:
			model.rotation.y += way * (1.0 - exp(-6.0 * delta))
	match role:
		&"wait":                             # schaut die Straße hinunter: kommt er?
			var look := sin(_t * 0.45)
			model.look(look * 0.5, 0.0)
			body.rotation.y = look * 0.35
			body.scale = Vector3(1, 1.0 + 0.012 * sin(_t * 2.1), 1)
			model.arms[0].rotation = Vector3(0, 0, -0.18)
			model.arms[1].rotation = Vector3(0, 0, 0.18)
		&"sit":                              # nickt langsam ein und schreckt wieder hoch
			var nod := fposmod(_t * 0.16, 1.0)
			body.rotation.x = -0.24 * smoothstep(0.1, 0.85, nod) * (1.0 - smoothstep(0.94, 0.97, nod))
			model.feet[0].position = Vector3(-0.17, 0.02, -0.38)
			model.feet[1].position = Vector3(0.17, 0.02, -0.38)
		&"music":
			body.rotation.z = sin(_t * 3.4) * 0.07
			body.position.y = absf(sin(_t * 3.4)) * 0.035
			model.look(sin(_t * 0.7) * 0.4, -0.05)
			_reach(1, Vector3(0.12, 0.45 + sin(_t * 13.6) * 0.07, -0.52))                    # schlägt an
			_reach(0, Vector3(-0.36 + 0.07 * sin(_t * 1.7), 0.62, -0.50))                     # greift
			_extra[0].rotation.z = PI - TILT + sin(_t * 3.4) * 0.03
		&"chess":                            # denkt sehr lange nach
			body.rotation.x = -0.10 + 0.03 * sin(_t * 0.6)
			model.look(sin(_t * 0.37) * 0.35, -0.3)
			_reach(1, Vector3(0.10, 0.56, -0.52))                                            # Hand am Kinn
			_reach(0, Vector3(-0.30, 0.40, -0.50))
			model.feet[0].position = Vector3(-0.17, 0.02, -0.28)
			model.feet[1].position = Vector3(0.17, 0.02, -0.28)
		&"kid":                              # sitzt auf der ersten Schaukel und schwingt mit
			if swings.is_empty():
				return
			var seat := swings[0].transform * Transform3D(Basis(), Vector3(0, -1.70, 0))
			var size: float = LOOKS[role].size
			model.transform = Transform3D(seat.basis.orthonormalized(), seat.origin).scaled_local(Vector3.ONE * size)
			for i in 2:
				model.arms[i].rotation = Vector3(0.9, 0, (-0.75 if i == 0 else 0.75))
				model.feet[i].position = Vector3(-0.16 if i == 0 else 0.16, 0.05, -0.36 - 0.10 * sin(_t * 2.35))
		&"digger":                           # schaut heraus, taucht ab, schaut wieder heraus
			var duck := smoothstep(0.80, 0.86, fposmod(_t * 0.09, 1.0)) * (1.0 - smoothstep(0.95, 1.0, fposmod(_t * 0.09, 1.0)))
			body.position.y = -0.55 * duck
			model.look(sin(_t * 0.8) * 0.45, 0.15)
			model.arms[1].rotation = Vector3(0, 0, 2.3 + sin(_t * 6.0) * 0.25 if fposmod(_t * 0.09, 1.0) < 0.18 else 0.2)


## Arm so drehen, dass die Hand zu einem Punkt vor dem Körper zeigt (Koordinaten des Blobs).
func _reach(arm: int, to: Vector3) -> void:
	model.arms[arm].quaternion = Quaternion(Vector3.DOWN, (to - model.arm_rest[arm]).normalized())
