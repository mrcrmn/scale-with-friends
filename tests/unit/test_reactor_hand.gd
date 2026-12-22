extends GutTest
## Hände am Handrad: Die Finger liegen am Kranz an, nichts steckt darin, und keine Hand greift auf eine Speiche.

const TOUCH := 0.004
const DEEP := 0.004


func test_griff_umschliesst_den_kranz() -> void:
	var r := ReactorHand.grip()
	for k in r.gaps.size():
		assert_between(r.gaps[k], -DEEP, TOUCH, "%s liegt an" % HandShape.CHAINS[k])
	assert_gt(r.palm, -DEEP, "Handteller steckt nicht im Kranz")


func test_haende_sitzen_aussen_am_kranz() -> void:
	for side: float in [-1.0, 1.0]:
		var angle := ReactorHand.SPREAD if side > 0.0 else PI - ReactorHand.SPREAD
		var hand := ReactorHand.grasp(angle, side)
		var rim := Vector3(cos(angle), sin(angle), 0.0)
		assert_gt(hand.origin.dot(rim), ReactorHand.RIM, "Handteller liegt außen an")
		assert_lt(hand.origin.distance_to(rim * ReactorHand.RIM), 0.1, "und nah am Kranz")
		assert_gt(hand.basis.determinant(), 0.0, "keine gespiegelte Hand")
		assert_gt(hand.basis.z.normalized().dot(Vector3.BACK), 0.7, "das Handgelenk zeigt zum Spieler")
	var right := ReactorHand.grasp(0.6, 1.0).origin
	var left := ReactorHand.grasp(PI - 0.6, -1.0).origin
	assert_almost_eq(left, right * Vector3(-1, 1, 1), Vector3.ONE * 0.001)


func test_keine_hand_greift_auf_eine_speiche() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var start := ReactorHand.SPREAD if side > 0.0 else PI - ReactorHand.SPREAD
		for step in 60:
			var turned := step * 0.31
			var at := start + (fposmod(turned / ReactorHand.ARC + 0.5 * i, 1.0) - 0.5) * ReactorHand.ARC
			var spoke := fposmod(at - turned, TAU / 5.0)
			assert_between(spoke, 0.4, TAU / 5.0 - 0.4, "Abstand zur nächsten Speiche")
