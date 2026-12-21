class_name CardboardBurst
extends RefCounted
## Kleine Pappfetzen, wenn eine Kiste aufgeht; nach ein paar Sekunden weg. Nur Optik.


static func spawn(parent: Node, at: Vector3, c: Color, size: Vector3) -> void:
	for i in 6:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.05
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		var piece := Vector3(randf_range(0.12, 0.3) * size.x / 0.6 + 0.05, 0.012, randf_range(0.1, 0.25))
		sh.size = piece
		col.shape = sh
		b.add_child(col)
		b.add_child(Shapes.box(piece, c, 0.004))
		b.position = at + Vector3(randf_range(-0.2, 0.2), size.y * 0.5 + 0.05, randf_range(-0.2, 0.2))
		b.rotation = Vector3(randf(), randf(), randf()) * TAU
		parent.add_child(b)
		b.linear_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(2.0, 3.5), randf_range(-2.0, 2.0))
		b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		parent.get_tree().create_timer(randf_range(3.5, 5.0)).timeout.connect(b.queue_free)
