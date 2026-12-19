extends GutTest
## Autopilot für --drive: lenkt zurück auf die Straße und folgt ihr.

var layout := ValleyLayout.new()


func test_geradeaus_auf_der_main_street() -> void:
	var s := RoadPilot.steer(layout.roads, Vector2(0, Street.Z), Vector2(1, 0))
	assert_almost_eq(s, 0.0, 0.05)


func test_lenkt_zur_strasse_zurueck() -> void:
	# Nördlich der Main Street (kleineres z), Fahrt nach Osten: die Straße liegt rechts
	assert_gt(RoadPilot.steer(layout.roads, Vector2(0, Street.Z - 8.0), Vector2(1, 0)), 0.1)
	# Südlich davon: links
	assert_lt(RoadPilot.steer(layout.roads, Vector2(0, Street.Z + 8.0), Vector2(1, 0)), -0.1)


func test_folgt_der_fahrtrichtung() -> void:
	# Fahrt nach Westen: Ziel liegt westlich
	var aim := RoadPilot.aim(layout.roads, Vector2(0, Street.Z), Vector2(-1, 0))
	assert_lt(aim.x, -10.0)
