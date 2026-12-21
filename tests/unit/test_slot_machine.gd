extends GutTest
## Automat in der Welt: Prompt, Einsatz wechseln, Drehung vom Host landet am richtigen Automaten.

class FakeLook:
	extends Node3D
	signal reel_stopped(index: int)
	signal finished(win: int)
	var spinning := false
	var text := ""
	var stops := PackedInt32Array()
	func is_spinning() -> bool:
		return spinning
	func set_text(t: String, _c := Color.WHITE) -> void:
		text = t
	func set_stops(s: PackedInt32Array) -> void:
		stops = s
	func spin(s: PackedInt32Array, _win: int) -> void:
		spinning = true
		stops = s


var _play: CasinoPlay
var _looks: Array = []


func before_each() -> void:
	_looks = [FakeLook.new(), FakeLook.new(), FakeLook.new()]
	_play = CasinoPlay.new()
	_play.setup(_looks, [Transform3D(), Transform3D(Basis(), Vector3(1.4, 0, 0)), Transform3D(Basis(), Vector3(2.8, 0, 0))])
	for l: Node in _looks:
		add_child_autofree(l)
	add_child_autofree(_play)


func test_einsatz_wechseln() -> void:
	var m := _play.machines[1]
	assert_eq(m.bet(), 10)
	assert_string_contains(m.interaction_prompt(null), "Spin for")
	for i in SlotLogic.BETS.size() - 1:
		m.inspect(null)
	assert_eq(m.bet(), 1000)
	assert_string_contains(_looks[1].text, "000")
	m.inspect(null)
	assert_eq(m.bet(), 10, "wieder von vorn")


func test_drehung_vom_host_trifft_den_richtigen_automaten() -> void:
	var stops := PackedInt32Array([2, 6, 2])
	_play._on_sim_event({"type": &"slot_spin", "machine": 2, "bet": 50, "stops": stops, "payout": 30})
	assert_eq(_looks[2].stops, stops)
	assert_false(_looks[0].spinning)
	_looks[2].spinning = false
	_looks[2].finished.emit(30)
	assert_string_contains(_looks[2].text, "500", "50 × 30 = 1500")
