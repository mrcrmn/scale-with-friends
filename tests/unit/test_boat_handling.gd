extends GutTest
## Fahrgefühl der Boote in Zahlen, gemessen auf dem Prüfstand (tests/support/boat_bench.gd) und gehalten in den
## Grenzen echter Boote dieser Größe: 4-m-Schlauchboot mit 20 PS, 7-m-Arbeitsboot, Tretboot.
## Neu messen: $GODOT --headless --path . -s tools/boat_bench.gd

const DINGHY := preload("res://data/boats/dinghy.tres")
const WORKBOAT := preload("res://data/boats/workboat.tres")
const PEDALO := preload("res://data/boats/pedalo.tres")

var _before: Array


func before_all() -> void:
	_before = [Waves.hs, Waves.time]


func after_all() -> void:
	Waves.hs = _before[0]
	Waves.time = _before[1]


## Schlauchboot: schießt los, hebt den Bug über den Buckel, legt sich dann flach und gleitet
func test_schlauchboot_kommt_ins_gleiten() -> void:
	var b := BoatBench.new(DINGHY)
	var s := b.sprint(16.0)
	assert_between(s.t25, 1.5, 3.5, "25 km/h")
	assert_between(s.t40, 3.0, 6.0, "40 km/h")
	assert_between(s.top, 40.0, 48.0, "Spitze")
	assert_between(s.plane, 18.0, 30.0, "gleitet ab")
	assert_between(s.max_trim, 7.0, 16.0, "Bug steigt am Buckel")
	assert_lt(s.run_trim, s.max_trim - 4.0, "und legt sich danach")
	assert_gt(s.lifted, 0.5, "der Druck unter dem Rumpf trägt")
	var c := b.coast()
	assert_between(c.way, 20.0, 55.0, "rollt aus statt zu bremsen")
	assert_between(c.time, 6.0, 15.0)


func test_vier_leute_bremsen_das_schlauchboot() -> void:
	var one := BoatBench.new(DINGHY).sprint(14.0)
	var four := BoatBench.new(DINGHY, 4).sprint(14.0)
	assert_gt(four.draft, one.draft + 0.02, "liegt tiefer")
	assert_lt(four.top, one.top - 7.0, "langsamer")
	assert_gt(four.top, 26.0, "aber noch flott")
	assert_gt(four.t25, one.t25 * 1.4)


## Arbeitsboot: schwer, satt, kein Gleiter
func test_arbeitsboot_ist_traege() -> void:
	var b := BoatBench.new(WORKBOAT)
	var s := b.sprint(20.0)
	assert_between(s.t25, 4.0, 8.0, "25 km/h")
	assert_between(s.top, 27.0, 34.0, "Spitze")
	assert_between(s.max_trim, 1.5, 6.0)
	assert_lt(s.lifted, 0.4, "bleibt Verdränger")
	var c := b.coast()
	assert_between(c.way, 30.0, 60.0, "schiebt lange nach")
	assert_gt(c.time, 12.0)


func test_ladung_drueckt_das_arbeitsboot_und_trimmt_es() -> void:
	var empty := BoatBench.new(WORKBOAT)
	empty.run(6.0)
	var stern := BoatBench.new(WORKBOAT, 1, [[400.0, Vector3(0, 0.6, -2.0)]])
	stern.run(6.0)
	assert_gt(stern.hull.draft, empty.hull.draft + 0.015, "400 kg machen Tiefgang")
	assert_lt(stern.trim(), empty.trim() - 0.5, "Ladung vorn drückt den Bug")
	var side := BoatBench.new(WORKBOAT, 1, [[400.0, Vector3(0.8, 0.6, 0.0)]])
	side.run(6.0)
	assert_gt(side.heel(), empty.heel() + 1.5, "Ladung rechts legt es nach rechts")


func test_tretboot_mit_zwei_paar_beinen() -> void:
	var one := BoatBench.new(PEDALO).sprint(14.0)
	var two := BoatBench.new(PEDALO, 2).sprint(14.0)
	assert_between(one.top, 4.5, 7.0)
	assert_gt(two.top, one.top, "zu zweit geht es schneller")
	assert_lt(two.top, 9.0)


## In der Kurve: nach innen geneigt, nach außen rutschend; das Arbeitsboot braucht doppelt so viel Platz
func test_wendekreis_und_schraeglage() -> void:
	var small := BoatBench.new(DINGHY)
	small.sprint(8.0)
	var k := small.circle(1.0, 14.0)
	assert_between(k.width, 13.0, 24.0, "Wendekreis Schlauchboot")
	assert_between(k.heel, 5.0, 16.0, "legt sich in die Kurve")
	assert_between(k.slip, 6.0, 22.0, "rutscht nach außen")
	assert_lt(k.kmh, 38.0, "die Kurve kostet Fahrt")
	var big := BoatBench.new(WORKBOAT)
	big.sprint(10.0)
	var w := big.circle(1.0, 24.0)
	assert_between(w.width, 32.0, 52.0, "Wendekreis Arbeitsboot")
	assert_lt(w.rate, k.rate * 0.6, "dreht träger")
	assert_lt(absf(w.heel), 5.0, "bleibt fast gerade")


func test_ruhige_hand_haelt_den_kurs() -> void:
	var off := []
	for hand: bool in [false, true]:
		var b := BoatBench.new(load("res://data/boats/dinghy.tres"))
		b.hand = hand
		b.gas = 1.0
		b.run(8.0)
		off.append(absf(rad_to_deg(b.xf.basis.get_euler().y)))
	gut.p("    Schlauchboot, allein, 8 s Vollgas: ohne Hand %.0f° neben dem Kurs, mit %.0f°" % off)
	assert_lt(off[1], 6.0, "wer nicht lenkt, fährt geradeaus")
	assert_lt(off[1], off[0])
	# Nach einer Kurve dreht das Boot aus und bleibt dann auf dem neuen Kurs
	var c := BoatBench.new(load("res://data/boats/dinghy.tres"))
	c.hand = true
	c.gas = 1.0
	c.run(5.0)
	c.helm = 1.0
	c.run(1.5)
	c.helm = 0.0
	c.run(2.0)
	var yaw := c.xf.basis.get_euler().y
	c.run(4.0)
	assert_lt(absf(rad_to_deg(angle_difference(yaw, c.xf.basis.get_euler().y))), 12.0)


func test_ohne_schub_kaum_ruder_und_rueckwaerts_langsam() -> void:
	var turned := []
	for power: float in [0.0, 0.45]:         # beide treiben mit 5 km/h: einmal ausgekuppelt, einmal mit Schub
		var b := BoatBench.new(DINGHY)
		b.run(3.0)
		b.vel = -b.xf.basis.z * 1.4
		b.gas = power
		b.helm = 1.0
		var bow := -b.xf.basis.z
		b.run(2.5)
		turned.append(rad_to_deg(bow.angle_to(-b.xf.basis.z)))
	assert_lt(turned[0], turned[1] * 0.6, "ohne Fahrtstrom dreht der Motor das Boot kaum")
	for tune: BoatTuning in [DINGHY, WORKBOAT]:
		var r := BoatBench.new(tune)
		r.gas = -1.0
		r.run(9.0)
		assert_between(-r.kmh(), 6.0, 13.0, "%s rückwärts" % tune.id)


## Eigenschwingungen: ein 200-kg-Boot wippt gut einmal je Sekunde, zwei Tonnen brauchen fast zwei Sekunden
func test_rollen_und_stampfen() -> void:
	var want := {&"dinghy": [0.9, 1.6], &"workboat": [0.4, 0.8], &"pedalo": [0.8, 1.5]}
	for tune: BoatTuning in [DINGHY, WORKBOAT, PEDALO]:
		var roll := BoatBench.new(tune).sway(2)
		var pitch := BoatBench.new(tune).sway(0, 0.3)
		assert_between(roll.hz, want[tune.id][0], want[tune.id][1], "%s rollt" % tune.id)
		assert_between(pitch.hz, want[tune.id][0], want[tune.id][1], "%s stampft" % tune.id)
		assert_between(roll.decay, 0.2, 0.92, "%s: schwingt aus, ohne zu zittern" % tune.id)


## Das kleine springt über Wellen, das große pflügt hindurch; keins kentert dabei
func test_wellen() -> void:
	var air := {}
	for tune: BoatTuning in [DINGHY, WORKBOAT]:
		var b := BoatBench.new(tune, 1, [], 0.55)
		b.xf.origin.z = 500.0
		b.gas = 1.0
		b.run(4.0)
		var sum := [0, 0.0]
		b.run(9.0, func() -> void:
			sum[0] += int(b.hull.wet <= 0.02)
			sum[1] = maxf(sum[1], absf(b.heel())))
		air[tune.id] = sum[0] / (9.0 / BoatBench.TICK)
		assert_lt(sum[1], 50.0, "%s bleibt aufrecht" % tune.id)
	assert_between(air[&"dinghy"], 0.03, 0.45, "Schlauchboot springt")
	assert_lt(air[&"workboat"], 0.03, "Arbeitsboot nicht")


func test_stroemung_und_wind_versetzen() -> void:
	var b := BoatBench.new(DINGHY)
	b.stream = Vector2(1.0, 0)
	b.run(14.0)
	assert_between(b.vel.x, 0.75, 1.1, "treibt mit dem Fluss")
	var w := BoatBench.new(PEDALO)
	w.wind = Vector2(9.0, 0)
	w.run(14.0)
	assert_between(w.vel.x, 0.1, 1.2, "Wind schiebt es ab, aber langsamer als er weht")
	var up := BoatBench.new(WORKBOAT)
	up.stream = Vector2(0, 1.5)              # Fahrt nach Norden gegen den Strom
	up.gas = 1.0
	up.run(14.0)
	var still := BoatBench.new(WORKBOAT)
	still.gas = 1.0
	still.run(14.0)
	assert_almost_eq(still.kmh() - up.kmh(), 5.4, 1.5, "gegen den Strom fehlt genau dessen Tempo")


## Der Bot aus der Vorführung fährt die Runde um den See (rund 800 m), bei leichtem Wellengang
func test_bot_faehrt_eine_runde() -> void:
	for tune: BoatTuning in [DINGHY, WORKBOAT]:
		var b := BoatBench.new(tune, 2, [], 0.25)
		var lap := BoatBot.LAKE_LAP
		b.xf.origin = Vector3(lap[-1].x, 0.05, lap[-1].y)
		var bot := BoatBot.new(lap, 1.0, false)
		var worst := 0.0
		while not bot.done() and b.t < 150.0:
			var want := bot.drive(b.xf, b.vel, 9.0 if tune == DINGHY else 20.0)
			b.gas = want.gas
			b.helm = want.helm
			b.step()
			worst = maxf(worst, absf(b.heel()))
		assert_true(bot.done(), "%s: Runde geschafft" % tune.id)
		assert_lt(worst, 35.0, tune.id)
		assert_lt(b.t, 140.0)
		gut.p("%s: Runde in %.1f s, größte Neigung %.0f°" % [tune.id, b.t, worst])
