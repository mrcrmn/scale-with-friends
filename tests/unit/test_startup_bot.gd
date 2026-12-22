extends GutTest
## Bots in jeder Rolle: Mit Können gelingt der Start mit jeder Mannschaft, zu viert flott, allein langsamer.

const DT := 1.0 / 20.0
const LIMIT := 600.0


## Ein Startversuch; gibt {"phase", "seconds", "stars", "missed", "reason"}
func _play(people: int, skill: float, seed: int, mercy := 0.0) -> Dictionary:
	var l := StartupLogic.new(seed)
	l.mercy = mercy
	var bots: Array[StartupBot] = []
	for i in people:
		bots.append(StartupBot.new(i + 1, skill, i == 0, seed))
		l.join(i + 1)
	l.start()
	while l.is_live() and l.elapsed < LIMIT:
		for b in bots:
			b.act(DT, l)
		l.step(DT)
		l.take_events()
	return {"phase": l.phase, "seconds": l.elapsed, "stars": l.stars(), "missed": l.missed, "reason": l.reason}


func _series(people: int, skill: float, runs := 8, mercy := 0.0) -> Dictionary:
	var won := 0
	var seconds := 0.0
	var stars := 0
	var why := {}
	for seed in range(1, runs + 1):
		var r := _play(people, skill, seed, mercy)
		if r.phase == StartupLogic.Phase.DONE:
			won += 1
			seconds += r.seconds
			stars += r.stars
		else:
			why[r.reason] = int(why.get(r.reason, 0)) + 1
	var out := {"won": float(won) / runs, "seconds": seconds / maxi(won, 1), "stars": float(stars) / maxi(won, 1)}
	gut.p("%d Leute, Können %.1f: %3.0f %% geschafft, %.0f s, %.1f Sterne %s" % [people, skill, out.won * 100.0, out.seconds, out.stars, why])
	return out


func test_good_crews_make_it() -> void:
	var solo := _series(1, 0.85)
	var duo := _series(2, 0.85)
	var trio := _series(3, 0.85)
	var four := _series(4, 0.85)
	for r: Dictionary in [solo, duo, trio, four]:
		assert_gt(float(r.won), 0.8)
	assert_between(float(four.seconds), 75.0, 170.0, "zu viert um die zwei Minuten")
	assert_between(float(solo.seconds), 130.0, 300.0, "allein höchstens fünf Minuten")
	assert_gt(float(solo.seconds), float(four.seconds), "allein dauert es länger")


func test_average_crews_have_a_chance() -> void:
	for people: int in [1, 4]:
		assert_gt(float(_series(people, 0.5).won), 0.4)


func test_beginners_trip_it_and_get_mercy() -> void:
	var hard := _series(4, 0.15)
	assert_lt(float(hard.won), 0.8, "ohne Können geht es öfter schief")
	var kind := _series(4, 0.15, 8, 1.0)
	assert_gt(float(kind.won), float(hard.won), "nach ein paar Fehlversuchen wird es leichter")
	assert_gt(float(kind.won), 0.5)
