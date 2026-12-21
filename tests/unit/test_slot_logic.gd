extends GutTest
## Spielautomat: Erwartungswert genau 0,99, Gewinne nach Tabelle, Walzen gleichverteilt.


func _stops(a: StringName, b: StringName, c: StringName) -> PackedInt32Array:
	return PackedInt32Array([SlotLogic.STRIP.find(a), SlotLogic.STRIP.find(b), SlotLogic.STRIP.find(c)])


func test_erwartungswert_ist_genau_99_prozent() -> void:
	assert_eq(SlotLogic.expected_value(), 0.99)


func test_gewinntabelle() -> void:
	assert_eq(SlotLogic.payout(_stops(&"unicorn", &"unicorn", &"unicorn")), 100)
	assert_eq(SlotLogic.payout(_stops(&"gpu", &"gpu", &"gpu")), 30)
	assert_eq(SlotLogic.payout(_stops(&"fan", &"gpu", &"fan")), 1, "zwei gleiche an beliebiger Stelle")
	assert_eq(SlotLogic.payout(_stops(&"server", &"unicorn", &"unicorn")), 2)
	assert_eq(SlotLogic.payout(_stops(&"server", &"server", &"gpu")), 0)
	assert_eq(SlotLogic.payout(_stops(&"unicorn", &"gpu", &"fan")), 0)


func test_wuerfeln_trifft_den_erwartungswert_ungefaehr() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var sum := 0
	var counts := PackedInt32Array()
	counts.resize(SlotLogic.STRIP.size())
	for i in 60000:
		var s := SlotLogic.roll(rng)
		sum += SlotLogic.payout(s)
		counts[s[0]] += 1
	assert_almost_eq(sum / 60000.0, 0.99, 0.08)
	for n in counts:
		assert_between(n, 5600, 6400, "jedes Fach etwa gleich oft")
