class_name GasGear
extends Node3D
## Flasche, Maske und Schlauch beim Inhalieren (assets/models/boost.glb). Sitzt am Blob der
## Mitspieler (Maske am Gesicht) oder in der Ich-Ansicht. Links ist immer die Maske, rechts die Flasche.

const FILE := "boost.glb"
const HAND_MASK := &"lachgas_maske_hand"   ## Maske ohne Kopfband; ihr Griff gilt auch am Gesicht
const HOSE_RADIUS := 0.0075
const HOSE_SAG := 0.05

var mask: Node3D
var bottle: Node3D
var _hose := MeshInstance3D.new()
var _ends := {}   ## Modell → [Anschluss, Richtung] in dessen Koordinaten


## mask_name: „lachgas_maske“ am Körper, „lachgas_maske_hand“ in der Ich-Ansicht.
func _init(mask_name: StringName, with_bottle: bool) -> void:
	name = "GasGear"
	mask = ModelShelf.take(FILE, mask_name)
	if mask:
		_ends[mask] = [extra(mask, "hose"), extra(mask, "hose_dir")]
	if with_bottle:
		bottle = ModelShelf.take(FILE, &"lachgas_flasche")
		if bottle:
			_ends[bottle] = [extra(bottle, "hose"), extra(bottle, "hose_dir")]
			var item := ItemDB.get_item(&"lachgas")
			ItemVisual.tint(bottle, item.color)
	_hose.material_override = ModelLib.material("gas_hose")
	add_child(_hose)


## Angabe aus Blender: „hose“ = Schlauchanschluss, „hose_dir“ = Richtung, in der er herauskommt.
static func extra(model: Node3D, key: String) -> Vector3:
	var at: Array = (model.get_meta("extras", {}) as Dictionary).get(key, [0.0, 0.0, 0.0])
	return Vector3(at[0], at[1], at[2])


## Schlauch neu ziehen: von der Maske zur Flasche, locker durchhängend.
func stretch() -> void:
	if mask == null or bottle == null:
		return
	var a := _end(mask)
	var b := _end(bottle)
	_hose.mesh = CableShape.mesh(CableShape.path(a[0], a[1], b[0], b[1], -100.0, HOSE_SAG), HOSE_RADIUS)


## Anschluss und Richtung in den Koordinaten dieses Knotens.
func _end(model: Node3D) -> Array[Vector3]:
	var to_me := global_transform.affine_inverse() * model.global_transform
	return [to_me * (_ends[model][0] as Vector3), (to_me.basis * (_ends[model][1] as Vector3)).normalized()]


func hose_visible(on: bool) -> void:
	_hose.visible = on

