extends GutTest
## Klang im Tunnel: Wo beginnt der Hall, wie weich kommt er, und bleibt der direkte Klang unberührt?

func _tube() -> TunnelTube:
	return TunnelTube.new(PackedVector3Array([Vector3(0, 1, 0), Vector3(0, 1, 40), Vector3(0, 2, 90)]), 4.2, 5.6)


func test_tiefe_zaehlt_ab_dem_naeheren_mund() -> void:
	var t := _tube()
	assert_almost_eq(t.length, 90.0, 0.01)
	assert_almost_eq(t.depth(Vector3(1, 2, 12)), 12.0, 0.01)
	assert_almost_eq(t.depth(Vector3(-2, 2.5, 85)), 5.0, 0.01)
	assert_almost_eq(t.depth(Vector3(0, 2, -4)), -4.0, 0.01, "vor dem Mund negativ")


func test_neben_und_ueber_dem_tunnel_klingt_es_normal() -> void:
	var t := _tube()
	for p: Vector3 in [Vector3(6, 2, 45), Vector3(0, 12, 45), Vector3(0, -4, 45), Vector3(0, 2, -30), Vector3(0, 2, 130)]:
		assert_eq(t.closeness(p), 0.0, str(p))


func test_uebergang_ist_weich_und_innen_voll() -> void:
	var t := _tube()
	assert_eq(t.closeness(Vector3(0, 2, 45)), 1.0)
	var before := 0.0
	for z in range(-14, 34):
		var now := t.closeness(Vector3(0, 2, z))
		assert_true(now >= before and now - before < 0.05, "bei %d m" % z)
		before = now


func test_tunnel_der_karte_ist_angeschlossen() -> void:
	var valley := ValleyLayout.new()
	var built := RoadStructures.new(valley)
	add_child_autofree(built)
	var spans := 0
	for r: Dictionary in valley.roads.roads:
		for sp: Dictionary in r.spans:
			spans += int(sp.kind == RoadNetwork.TUNNEL)
	assert_gt(spans, 0)
	var airs := built.find_children("*", "TunnelAir", false, false)
	assert_eq(airs.size(), 1, "ein Hall für alle Tunnel")
	var air: TunnelAir = airs[0]
	assert_eq(air.tubes.size(), spans)
	var line := air.tubes[0].line
	assert_eq(air.at(line[line.size() / 2] + Vector3.UP), 1.0)
	assert_eq(air.at(Vector3(0, 1, 0)), 0.0, "an der Garage")


func test_hall_kommt_nur_dazu_und_nie_ruckartig() -> void:
	var air := TunnelAir.new()
	air.tubes.append(_tube())
	add_child_autofree(air)
	var bus := AudioServer.get_bus_index(Sfx.BUS_WORLD)
	var hall := air.reverb()
	var count := AudioServer.get_bus_effect_count(bus)
	var again := TunnelAir.new()
	add_child_autofree(again)
	assert_same(again.reverb(), hall, "neue Welt, derselbe Effekt")
	assert_eq(AudioServer.get_bus_effect_count(bus), count)
	again.set_process(false)
	air.set_process(false)
	var step := 0.0
	for i in 200:
		var before := hall.wet
		air.follow(1.0, 1.0 / 60.0)      # die Kamera springt mitten in den Tunnel
		step = maxf(step, hall.wet - before)
		assert_eq(hall.dry, 1.0, "der direkte Klang bleibt")
	assert_lt(step, TunnelAir.WET * 0.05)
	assert_gt(hall.wet, TunnelAir.WET * 0.95)
	assert_true(AudioServer.is_bus_effect_enabled(bus, air.slot()))
	for i in 600:
		air.follow(0.0, 1.0 / 60.0)
	assert_false(AudioServer.is_bus_effect_enabled(bus, air.slot()), "im Freien rechnet nichts")


func test_zurueck_im_menue_hallt_nichts_nach() -> void:
	var air := TunnelAir.new()
	add_child(air)
	for i in 60:
		air.follow(1.0, 0.1)
	var slot := air.slot()
	air.free()
	assert_false(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(Sfx.BUS_WORLD), slot))
