class_name SolarRow
extends StaticBody3D
## Eine Reihe Paneele zum Anfassen: Wer mit dem Wischer davor steht, putzt Tisch für Tisch (MopHand).
## Zählt in Baufolge; gezeichnet wird sie von SolarFarm.

var farm: Node3D                 ## SolarFarm
var row := 0


func _init(f: Node3D, plan: RenewablesPlan, r: int) -> void:
	farm = f
	row = r
	name = "Reihe%d" % r
	collision_layer = SolidBuilder.LAYER
	collision_mask = 0
	var span := plan.row_span()
	var long := span.y - span.x
	position = Vector3((span.x + span.y) * 0.5, plan.y, plan.row_z(r))
	_box(Vector3(long, 0.16, RenewablesPlan.PANEL.y), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(RenewablesPlan.TILT)), Vector3(0, RenewablesPlan.PANEL_Y, 0)))
	_box(Vector3(long, 1.5, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 0.75, 0)))      # Pfosten


func _box(size: Vector3, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.transform = at
	add_child(c)


func set_standing(on: bool) -> void:
	visible = on
	for c: Node in get_children():
		(c as CollisionShape3D).set_deferred("disabled", not on)


## Oberseite der Paneele als Lage: x entlang der Reihe, y aus dem Glas heraus, z die Schräge hinunter
func glass() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(RenewablesPlan.TILT)), Vector3(0, RenewablesPlan.PANEL_Y + 0.1, 0))


## Schaut dieses Auge auf das Glas (und nicht von hinten auf die Gestelle)?
func seen_from(eye: Vector3) -> bool:
	return (glass().affine_inverse() * eye).y > 0.15


func interaction_prompt(blob: Node) -> String:
	return farm.row_prompt(self, blob as Blob)
