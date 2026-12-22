extends GutTest
## Der Paketbote ist fest: Er hält Spieler auf und schiebt sie, klemmt aber niemanden ein.

const DT := 1.0 / 60.0

var body: CourierBody
var walker: CharacterBody3D


func before_each() -> void:
	body = CourierBody.new()
	add_child_autofree(body)
	walker = CharacterBody3D.new()
	walker.collision_layer = Blob.LAYER
	walker.collision_mask = Blob.MASK
	walker.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Blob.RADIUS
	shape.height = Blob.HEIGHT
	col.shape = shape
	col.position.y = Blob.HEIGHT * 0.5
	walker.add_child(col)
	add_child_autofree(walker)


func _wall(at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 4, 6)
	col.shape = box
	wall.add_child(col)
	wall.position = at
	add_child_autofree(wall)


func _tick(feet: Vector3, push := Vector3.ZERO) -> void:
	await get_tree().physics_frame
	body.follow(feet, [walker.global_position] as Array[Vector3], DT)
	walker.velocity = push
	walker.move_and_slide()


func test_haelt_einen_laufenden_spieler_auf() -> void:
	walker.position = Vector3(-3, 0, 0)
	for i in 120:
		await _tick(Vector3.ZERO, Vector3(5, 0, 0))
	assert_true(body.is_solid())
	assert_lt(walker.position.x, -(CourierBody.RADIUS + Blob.RADIUS) + CourierBody.SQUEEZE, "kommt nicht hindurch")


func test_schiebt_wer_im_weg_steht_vor_sich_her() -> void:
	walker.position = Vector3(1.5, 0, 0)
	for i in 90:
		await _tick(Vector3(Courier.SPEED * DT * i, 0, 0))
	assert_true(body.is_solid())
	assert_gt(walker.position.x, 3.8 + CourierBody.RADIUS)


func test_klemmt_niemanden_an_der_wand_ein() -> void:
	_wall(Vector3(2.0, 0, 0))              # Vorderseite bei x = 1,8
	walker.position = Vector3(1.8 - Blob.RADIUS - 0.02, 0, 0)
	var gave_way := false
	for i in 150:
		await _tick(Vector3(minf(Courier.SPEED * DT * i, 1.8 - CourierBody.RADIUS), 0, 0))
		gave_way = gave_way or not body.is_solid()
		assert_lt(walker.position.x, 1.8 - Blob.RADIUS + 0.06, "nicht durch die Wand gedrückt")
	assert_true(gave_way)
	for i in 60:
		await _tick(Vector3(1.8 - CourierBody.RADIUS, 0, 0), Vector3(-3, 0, 0))
	assert_lt(walker.position.x, 0.5, "und kommt heraus")
	for i in 5:
		await _tick(Vector3(1.8 - CourierBody.RADIUS, 0, 0))
	assert_true(body.is_solid(), "danach ist er wieder fest")


func test_wer_beim_aussteigen_im_weg_steht_wird_nicht_weggestossen() -> void:
	walker.position = Vector3(0.1, 0, 0)
	for i in 30:
		await _tick(Vector3.ZERO)
	assert_almost_eq(walker.position.x, 0.1, 0.01)
	assert_false(body.is_solid())


func test_auf_dem_kopf_zaehlt_nicht_als_eingeklemmt() -> void:
	assert_eq(CourierBody.overlap(Vector3.ZERO, Vector3(0, CourierBody.HEIGHT, 0)), -INF)
	assert_gt(CourierBody.overlap(Vector3.ZERO, Vector3(0.2, 0.2, 0)), CourierBody.CRUSH)
	assert_eq(CourierBody.tightness(0.0, 0.15, DT), DT, "kurz eng ist erlaubt")
	assert_eq(CourierBody.tightness(0.0, 0.05, DT), 0.0, "bloß berührt")
	assert_eq(CourierBody.tightness(CourierBody.PATIENCE, 0.0, DT), CourierBody.PATIENCE, "erst mit Luft dazwischen wieder fest")
