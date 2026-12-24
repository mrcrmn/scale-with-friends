extends GutTest
## Regen und Schnee enden an Dächern mit Kollision (ShelterMap misst mit Strahlen von oben). Hier steht,
## dass jedes neue begehbare Haus überall ein Dach hat und seine Räume trocken bleiben.

const HEAD := 1.9                   ## m über dem Boden: So hoch muss das Dach mindestens liegen
const GRID := 0.75


func after_each() -> void:
	Game.stop()


## Felder der Fläche (lokal zu host), über denen das erste Hindernis von oben zu tief liegt oder fehlt
func _leaks(host: Node3D, area: Rect2, ground: float) -> Array[Vector2]:
	await wait_physics_frames(3)
	var space := host.get_world_3d().direct_space_state
	var out: Array[Vector2] = []
	var x := area.position.x
	while x <= area.end.x:
		var z := area.position.y
		while z <= area.end.y:
			var at := host.to_global(Vector3(x, 0.0, z))
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, ShelterMap.TOP, at.z), Vector3(at.x, ShelterMap.BOTTOM, at.z), ShelterMap.LAYER)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.position.y < host.global_position.y + ground + HEAD:
				out.append(Vector2(x, z))
			z += GRID
		x += GRID
	return out


func test_wohnhaus() -> void:
	var house := House42.new()
	add_child_autofree(house)
	assert_eq(await _leaks(house, HousePlan.INNER, HousePlan.FLOOR), [] as Array[Vector2])


func test_bar() -> void:
	var bar := Bar.new()
	add_child_autofree(bar)
	assert_eq(await _leaks(bar, Rect2(-Bar.IN, Bar.WALL, Bar.IN * 2.0, Bar.DEPTH - Bar.WALL * 2.0), Bar.FLOOR_Y), [] as Array[Vector2])


func test_rechenzentrum() -> void:
	Game.start()
	var d := Datacenter.new()
	add_child_autofree(d)
	Game.sim.sites.rent(Datacenter.SITE)
	d.refresh()
	var half := DatacenterPlan.INNER * 0.5
	assert_eq(await _leaks(d, Rect2(-half.x, -half.z, half.x * 2.0, half.z * 2.0), 0.0), [] as Array[Vector2])


func test_kraftwerkshalle_nach_der_renovierung() -> void:
	var station := PowerStation.new()
	add_child_autofree(station)
	station.show_state(PowerStation.RUNNING, 1.0)
	assert_eq(await _leaks(station, PowerStationPlan.HALL.grow(-0.6), PowerStationPlan.FLOOR_Y), [] as Array[Vector2])


func test_laeden() -> void:
	for id: StringName in StoreShelf.NAMES:
		var s := Store.new(id)
		add_child_autofree(s)
		if id == StoreShelf.BLITZBYTE:            # Das Dach gehört zum Haus (world/shop.gd)
			continue
		var plan := StorePlan.of(id)
		assert_eq(await _leaks(s, Rect2(-plan.half, plan.back, plan.half * 2.0, plan.front - plan.back), StorePlan.FLOOR), [] as Array[Vector2], String(id))
