class_name ReactorHud
extends CanvasLayer
## Anzeigen beim Hochfahren: für alle im Kraftwerk Stufe, Fortschritt, Risiko und Ansagen; am Pult die
## Konsole mit Leistung, Druck und Ventiltasten; am Ventil das Handrad mit der verlangten Stellung;
## danach das Ergebnis. Liest nur ReactorSync, schickt nichts.

const TOP_W := 640.0
const DESK := Vector2(1240.0, 292.0)
const TICKER_S := 3.2

var sync: ReactorSync
var _c: Control
var _t := 0.0
var _ticker := {}            ## {"text", "color", "left"}
var _pulse := 0.0            ## Aufleuchten bei einer neuen Stufe
var _why := {}               ## Ventil → warum es klemmt
var _hid := false


func _init(owner_sync: ReactorSync) -> void:
	sync = owner_sync
	name = "ReactorHud"
	layer = 5


func _ready() -> void:
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_paint)
	add_child(_c)


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(_pulse - delta * 1.4, 0.0)
	if not _ticker.is_empty():
		_ticker.left -= delta
		if _ticker.left <= 0.0:
			_ticker = {}
	var seated := sync.my_seat >= 0
	if seated != _hid and sync.world.hud:
		_hid = seated
		sync.world.hud.visible = not seated      # Hotbar und Fadenkreuz stören am Platz
	_c.visible = seated or not sync.result.is_empty() or sync.logic.is_live() and sync.near()
	if _c.visible:
		_c.queue_redraw()


## Ereignis des Startversuchs: kurze Zeile in der Bildmitte
func tell(e: Dictionary) -> void:
	var valve := int(e.get("valve", -1))
	match e.get("type", &""):
		&"stage":
			_pulse = 1.0
			_say(tr("Stage %d: %s") % [int(e.stage) + 1, tr(StartupLogic.STAGE_NAMES[int(e.stage)])], UiKit.MINT)
		&"jam":
			_why[valve] = String(e.why)
		&"unjam":
			_say(tr("Valve %d moves again!") % (valve + 1), UiKit.MINT)
		&"order_done":
			_say(tr("Valve %d is set. Nice!") % (valve + 1), UiKit.MINT)
		&"order_missed":
			_say(tr("Valve %d was too late!") % (valve + 1), UiKit.ALARM)
		&"surge":
			_say(tr(String(e.why)), UiKit.BUTTER)
		&"sync":
			_pulse = 1.0
			_say(tr("Full power! Now sync it to the grid."), UiKit.SKY)
		&"sync_hit":
			_say(tr("Phase %d of 3 locked in!") % int(e.hits), UiKit.MINT)
		&"sync_miss":
			_say(tr("Out of step! Wait for the top."), UiKit.ALARM)


func _say(text: String, color: Color) -> void:
	_ticker = {"text": text, "color": color, "left": TICKER_S}


func _logic() -> StartupLogic:
	return sync.logic


func _blink(rate := 3.0) -> float:
	return 0.5 + 0.5 * sin(_t * TAU * rate * 0.5)


# --- Zeichnen ---------------------------------------------------------------------------

func _paint() -> void:
	var size := _c.size
	var l := _logic()
	if l.is_live():
		_draw_edge(size)
		_draw_stage(Vector2(size.x * 0.5, 24.0))
		if sync.my_seat == StartupLogic.DESK:
			_draw_desk(Rect2((size.x - DESK.x) * 0.5, size.y - DESK.y - 18.0, DESK.x, DESK.y))
		else:
			_draw_orders(Vector2(size.x * 0.5, 172.0))
			if sync.my_seat > 0:
				_draw_valve(Vector2(size.x * 0.5, size.y - 168.0), sync.my_seat - 1)
			_draw_markers()
		_draw_ticker(Vector2(size.x * 0.5, size.y * 0.42))
	elif not sync.result.is_empty():
		_draw_result(Vector2(size.x * 0.5, size.y * 0.66))


## Roter Rand, der mit dem Risiko pocht
func _draw_edge(size: Vector2) -> void:
	var k := smoothstep(StartupLogic.WARN_AT, 1.0, sync.view.risk)
	if k <= 0.0:
		return
	var a := k * (0.35 + 0.4 * _blink(1.0 + 2.0 * k))
	for i in 8:
		var w := 9.0
		var r := Rect2(Vector2.ONE * w * i, size - Vector2.ONE * w * i * 2.0)
		_c.draw_rect(r, Color(UiKit.ALARM, a * (1.0 - i / 8.0)), false, w)


func _draw_stage(top: Vector2) -> void:
	var l := _logic()
	var v := sync.view
	var r := Rect2(top.x - TOP_W * 0.5, top.y, TOP_W, 112.0)
	ReactorDials.panel(_c, r, UiKit.PAPER.lerp(UiKit.MINT_BG, _pulse))
	var x := r.position.x + 22.0
	var syncing := l.phase == StartupLogic.Phase.SYNC
	var title := tr("Sync to the grid") if syncing else tr(StartupLogic.STAGE_NAMES[l.stage])
	var count := "%d / %d" % [l.stage + 1 + (1 if syncing else 0), StartupLogic.STAGES + 1]
	ReactorDials.text(_c, Vector2(r.end.x - 22.0, r.position.y + 27.0), PlantNews.clock(l.elapsed), 19, UiKit.SOFT, &"mono", HORIZONTAL_ALIGNMENT_RIGHT)
	ReactorDials.text(_c, Vector2(x, r.position.y + 27.0), count, 19, UiKit.SOFT, &"mono", HORIZONTAL_ALIGNMENT_LEFT)
	ReactorDials.text(_c, Vector2(top.x, r.position.y + 27.0), title, 25, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_CENTER, TOP_W - 200.0)
	var ok := l.operator() != 0 and l.power_ok() and l.pressure_ok()
	var part := float(l.hits) / StartupLogic.SYNC_HITS if syncing else v.hold / l.hold_need()
	ReactorDials.bar(_c, Rect2(x, r.position.y + 47.0, TOP_W - 44.0, 20.0), part, UiKit.MINT if ok or syncing else UiKit.SAND)
	var hint := _stage_hint(ok, syncing)
	ReactorDials.text(_c, Vector2(top.x, r.position.y + 57.0), hint, 14, UiKit.INK, &"bold", HORIZONTAL_ALIGNMENT_CENTER, TOP_W - 60.0)
	var tone := UiKit.ALARM if v.risk >= StartupLogic.ALARM_AT else (UiKit.BUTTER if v.risk >= StartupLogic.WARN_AT else UiKit.SKY)
	if v.risk >= StartupLogic.ALARM_AT:
		tone = tone.lerp(UiKit.RED, _blink())
	var cap := tr("Risk")
	var w := ReactorDials.width_of(cap, 15) + 14.0
	ReactorDials.text(_c, Vector2(x, r.position.y + 89.0), cap, 15, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_LEFT)
	ReactorDials.bar(_c, Rect2(x + w, r.position.y + 81.0, TOP_W - 44.0 - w, 16.0), v.risk, tone, [StartupLogic.WARN_AT, StartupLogic.ALARM_AT])


func _stage_hint(ok: bool, syncing: bool) -> String:
	var l := _logic()
	if syncing:
		return tr("Throw all three switches")
	if l.operator() == 0:
		return tr("Nobody at the desk")
	if not ok:
		if not l.power_ok():
			return tr("More power") if l.power < l.band().x else tr("Less power")
		return tr("Vent more steam") if l.pressure > 0.5 else tr("Close the vent a little")
	if l.hold >= l.hold_need():
		return tr("Waiting for the valves")
	return tr("Hold it steady")


## Offene Ansagen für die Leute an den Ventilen
func _draw_orders(top: Vector2) -> void:
	var y := top.y
	var called := _logic().orders.filter(func(o: Dictionary) -> bool: return o.called)
	if called.is_empty() and sync.my_seat < 0:
		var tip := tr("Grab a valve and wait for the call!") if _logic().crew.size() > 1 else tr("Set the valve, then hurry back to the desk")
		_pill(Vector2(top.x, y), tip, 19, UiKit.PAPER)
	for o: Dictionary in called:
		var color := ReactorDials.VALVE_COLORS[o.valve]
		var left := float(o.left) / float(o.total)
		var mine := sync.my_seat == int(o.valve) + 1
		var label := "%s → %s" % [tr(StartupLogic.VALVE_NAMES[o.valve]), tr(StartupLogic.position_text(o.want))]
		var w := maxf(ReactorDials.width_of(label, 23, &"title") + 150.0, 380.0)
		var r := Rect2(top.x - w * 0.5, y - 24.0, w, 50.0)
		ReactorDials.panel(_c, r, UiKit.PAPER if left > 0.3 or _blink() > 0.5 else UiKit.ALARM_BG, 25, 6 if mine else 4, 4 if mine else 3)
		var fill := Rect2(r.position + Vector2(52.0, 39.0), Vector2((w - 74.0) * clampf(left, 0.0, 1.0), 6.0))
		_c.draw_rect(fill, color if left > 0.3 else UiKit.ALARM)
		_c.draw_circle(r.position + Vector2(26.0, 25.0), 19.0, UiKit.INK)
		_c.draw_circle(r.position + Vector2(26.0, 25.0), 16.0, color)
		ReactorDials.text(_c, r.position + Vector2(26.0, 25.0), str(int(o.valve) + 1), 22, UiKit.INK, &"title")
		ReactorDials.text(_c, r.position + Vector2(56.0, 22.0), label, 23, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_LEFT, w - 130.0)
		ReactorDials.text(_c, Vector2(r.end.x - 20.0, r.position.y + 22.0), str(ceili(float(o.left))), 21, UiKit.INK, &"mono", HORIZONTAL_ALIGNMENT_RIGHT)
		y += 58.0


## Marken über den gefragten Ventilen, auch durch Wände und vom Bildrand aus
func _draw_markers() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for o: Dictionary in _logic().orders:
		if not o.called or sync.my_seat == int(o.valve) + 1:
			continue
		var at := sync.wheel_at(o.valve) + Vector3.UP * 0.95
		var p := cam.unproject_position(at)
		if cam.is_position_behind(at):
			p = Vector2(_c.size.x - p.x, _c.size.y)
		p = p.clamp(Vector2(70, 330), _c.size - Vector2(70, 90))
		p.y += sin(_t * 5.0) * 5.0
		var color := ReactorDials.VALVE_COLORS[o.valve]
		_c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 40), p + Vector2(-13, 20), p + Vector2(13, 20)]), UiKit.INK)
		_c.draw_circle(p, 27.0, UiKit.INK)
		_c.draw_circle(p, 23.0, color)
		ReactorDials.text(_c, p, str(int(o.valve) + 1), 27, UiKit.INK, &"title")


## Am Ventil: Handrad mit der verlangten Stellung
func _draw_valve(mid: Vector2, valve: int) -> void:
	var l := _logic()
	var v := sync.view
	var want := -1.0
	for o: Dictionary in l.orders:
		if o.valve == valve and o.called:
			want = o.want
	var color := ReactorDials.VALVE_COLORS[valve]
	var r := Rect2(mid.x - 330.0, mid.y - 122.0, 660.0, 272.0)
	ReactorDials.panel(_c, r, UiKit.PAPER)
	var at := r.position + Vector2(140.0, 128.0)
	var jam := v.jams[valve]
	ReactorDials.wheel(_c, at, 92.0, v.valves[valve], want, color, minf(jam * 3.0, 1.0), _t if absf(sync._axis.x) > 0.1 or jam > 0.0 else 0.0)
	var cap := UiKit.SOFT
	ReactorDials.text(_c, at + Vector2(-86, 104), tr("CLOSED"), 13, cap, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 90.0)
	ReactorDials.text(_c, at + Vector2(86, 104), tr("OPEN"), 13, cap, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 90.0)
	var x := r.position.x + 272.0
	var w := r.end.x - x - 24.0
	ReactorDials.text(_c, Vector2(x, r.position.y + 38.0), tr("Valve %d · %s") % [valve + 1, tr(StartupLogic.VALVE_NAMES[valve])], 24, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_LEFT, w)
	var y := r.position.y + 92.0
	if jam > 0.02:
		ReactorDials.text(_c, Vector2(x, y), tr("It's stuck!"), 32, UiKit.RED, &"title", HORIZONTAL_ALIGNMENT_LEFT, w)
		ReactorDials.text(_c, Vector2(x, y + 34.0), tr(String(_why.get(valve, StartupLogic.JAMS[0]))), 17, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_LEFT, w)
		ReactorDials.bar(_c, Rect2(x, y + 54.0, w, 18.0), 1.0 - jam, UiKit.CORAL)
		_keys(Vector2(x, y + 104.0), [[KeyText.cap("Space"), tr("Hammer it loose!"), _blink(6.0) > 0.5]])
		return
	if want >= 0.0:
		ReactorDials.text(_c, Vector2(x, y), tr("Turn it to"), 17, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_LEFT, w)
		var there := absf(l.valves[valve] - want) <= StartupLogic.TOLERANCE
		ReactorDials.text(_c, Vector2(x, y + 36.0), tr(StartupLogic.position_text(want)), 42, UiKit.GREEN if there else UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_LEFT, w)
	else:
		ReactorDials.text(_c, Vector2(x, y), tr("Nothing to do here"), 22, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_LEFT, w)
		ReactorDials.text(_c, Vector2(x, y + 32.0), tr("Wait for the call or switch valves."), 16, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_LEFT, w)
	var turn := [[KeyText.of("stick_l_x", ""), tr("Turn"), absf(sync._axis.x) > 0.1]] if InputDevice.on_pad() \
		else [[KeyText.of("move_left", "A"), "", sync._axis.x < -0.1], [KeyText.of("move_right", "D"), tr("Turn"), sync._axis.x > 0.1]]
	_keys(Vector2(x, y + 104.0), turn + [[KeyText.cap("E"), tr("Let go"), false]])


## Tasten mit Beschriftung in einer Reihe: [Taste, Text, gedrückt]
func _keys(at: Vector2, list: Array) -> void:
	var x := at.x
	for k: Array in list:
		var w := KeyCap.wide(k[0], 16, 30.0)
		ReactorDials.key(_c, Vector2(x + w * 0.5, at.y), k[0], k[2])
		x += w + 8.0
		if k[1] != "":
			ReactorDials.text(_c, Vector2(x, at.y), k[1], 16, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_LEFT)
			x += ReactorDials.width_of(k[1], 16) + 20.0


# --- Konsole am Pult --------------------------------------------------------------------

func _draw_desk(r: Rect2) -> void:
	var l := _logic()
	var v := sync.view
	var ax := sync._axis
	ReactorDials.panel(_c, r, UiKit.NIGHT3, 26, 8, 4)
	for p: Vector2 in [Vector2(18, 18), Vector2(r.size.x - 18, 18), Vector2(18, r.size.y - 18), Vector2(r.size.x - 18, r.size.y - 18)]:
		_c.draw_circle(r.position + p, 6.0, UiKit.INK)
		_c.draw_circle(r.position + p, 4.0, UiKit.MUTE)
	_corner(Vector2(r.end.x - 26.0, r.position.y - 26.0), [[KeyText.cap("F"), tr("Emergency stop")], [KeyText.cap("E"), tr("Get up")]])
	var band := l.band()
	var y := r.position.y + 134.0
	var left := r.position.x + 146.0
	var right := r.end.x - 146.0
	ReactorDials.gauge(_c, Vector2(left, y), 106.0, v.power, [[band, UiKit.MINT], [Vector2(minf(band.y + 0.05, 1.0), 1.0), UiKit.ALARM_BG]], l.power_ok(), v.rods)
	ReactorDials.lever(_c, Rect2(left + 142.0, y - 72.0, 16.0, 150.0), v.rods, UiKit.CORAL, ax.y > 0.1, ax.y < -0.1)
	var ok := StartupLogic.PRESSURE_OK
	var red := StartupLogic.PRESSURE_RED
	ReactorDials.gauge(_c, Vector2(right, y), 106.0, v.pressure, [[Vector2(0.0, red.x), UiKit.ALARM], [Vector2(red.x, ok.x), UiKit.BUTTER],
		[ok, UiKit.MINT], [Vector2(ok.y, red.y), UiKit.BUTTER], [Vector2(red.y, 1.0), UiKit.ALARM]], l.pressure_ok())
	ReactorDials.lever(_c, Rect2(right - 158.0, y - 72.0, 16.0, 150.0), v.vent, UiKit.SKY, ax.x > 0.1, ax.x < -0.1)
	var base := r.end.y - 27.0
	_desk_label(Vector2(left + 30.0, base), "stick_l_y", [["move_forward", "W"], ["move_back", "S"]], tr("Power"), ax.y > 0.1, ax.y < -0.1)
	_desk_label(Vector2(right - 30.0, base), "stick_l_x", [["move_right", "D"], ["move_left", "A"]], tr("Steam vent"), ax.x > 0.1, ax.x < -0.1)
	var mid := Rect2(left + 190.0, r.position.y + 22.0, right - left - 380.0, r.size.y - 44.0)
	if l.phase == StartupLogic.Phase.SYNC:
		ReactorDials.sync_dial(_c, mid.get_center() - Vector2(0, 14.0), 96.0, v.needle, l.hits, _blink())
		var knob := KeyText.cap("Space")
		var w := KeyCap.wide(knob, 16, 30.0)
		var text := tr("when the needle points up")
		var x := mid.get_center().x - (w + 8.0 + ReactorDials.width_of(text, 16)) * 0.5
		ReactorDials.key(_c, Vector2(x + w * 0.5, base), knob, false)
		ReactorDials.text(_c, Vector2(x + w + 8.0, base), text, 16, UiKit.PAPER, &"bold", HORIZONTAL_ALIGNMENT_LEFT)
		return
	_draw_calls(mid)


## Reihe von Tasten auf dunklem Grund, rechtsbündig
func _corner(right: Vector2, list: Array) -> void:
	var w := 18.0
	for k: Array in list:
		w += KeyCap.wide(k[0], 16, 30.0) + 8.0 + ReactorDials.width_of(k[1], 15) + 18.0
	_c.draw_style_box(UiKit.box(Color(UiKit.NIGHT3, 0.92), 20, 3, UiKit.INK, 3, 0), Rect2(right.x - w, right.y - 21.0, w, 42.0))
	var x := right.x - w + 18.0
	for k: Array in list:
		var key := KeyCap.wide(k[0], 16, 30.0)
		ReactorDials.key(_c, Vector2(x + key * 0.5, right.y - 1.0), k[0])
		x += key + 8.0
		ReactorDials.text(_c, Vector2(x, right.y), k[1], 15, UiKit.PAPER, &"bold", HORIZONTAL_ALIGNMENT_LEFT)
		x += ReactorDials.width_of(k[1], 15) + 18.0


## stick: Teil des Pads, keys: dieselben Eingaben auf der Tastatur [[Eingabe, Taste], …]
func _desk_label(at: Vector2, stick: String, keys: Array, text: String, a_down: bool, b_down: bool) -> void:
	var w := ReactorDials.width_of(text, 17)
	if InputDevice.on_pad():
		ReactorDials.key(_c, at + Vector2(-w * 0.5 - 38.0, 0.0), KeyText.of(stick, ""), a_down or b_down)
	else:
		ReactorDials.key(_c, at + Vector2(-w * 0.5 - 60.0, 0.0), KeyText.of(keys[0][0], keys[0][1]), a_down)
		ReactorDials.key(_c, at + Vector2(-w * 0.5 - 25.0, 0.0), KeyText.of(keys[1][0], keys[1][1]), b_down)
	ReactorDials.text(_c, at + Vector2(w * 0.5, 0.0), text, 17, UiKit.PAPER, &"bold", HORIZONTAL_ALIGNMENT_RIGHT)


## Die vier Ventiltasten: Was verlangt ist, blinkt, bis es durchgesagt ist.
func _draw_calls(area: Rect2) -> void:
	var l := _logic()
	var gap := 12.0
	var w := (area.size.x - gap * 3.0) / 4.0
	for i in StartupLogic.VALVES:
		var r := Rect2(area.position.x + (w + gap) * i, area.position.y, w, area.size.y - 42.0)
		var o := {}
		for x: Dictionary in l.orders:
			if x.valve == i:
				o = x
		var color := ReactorDials.VALVE_COLORS[i]
		var urgent: bool = not o.is_empty() and not o.called
		var bg := UiKit.PAPER if not o.is_empty() else UiKit.MUTE
		if urgent:
			bg = bg.lerp(UiKit.BUTTER, _blink(4.0))
		ReactorDials.panel(_c, r, bg, 14, 3 if o.is_empty() else 5)
		var mid := r.get_center().x
		_c.draw_circle(Vector2(mid, r.position.y + 32.0), 22.0, UiKit.INK)
		_c.draw_circle(Vector2(mid, r.position.y + 32.0), 19.0, color)
		ReactorDials.text(_c, Vector2(mid, r.position.y + 32.0), str(i + 1), 25, UiKit.INK, &"title")
		if InputDevice.on_pad():
			ReactorDials.key(_c, Vector2(r.end.x - 22.0, r.position.y + 24.0), KeyText.of(ReactorSync.PAD_CALLS[i], ""), false, 12)
		ReactorDials.text(_c, Vector2(mid, r.position.y + 68.0), tr(StartupLogic.VALVE_NAMES[i]), 15, UiKit.INK, &"bold", HORIZONTAL_ALIGNMENT_CENTER, w - 14.0)
		# Kleiner Balken: Stellung des Rads mit den drei Rasten
		var track := Rect2(r.position.x + 14.0, r.position.y + 86.0, w - 28.0, 12.0)
		ReactorDials.bar(_c, track, sync.view.valves[i], color, [0.5])
		if o.is_empty():
			ReactorDials.text(_c, Vector2(mid, r.position.y + 128.0), tr("OK"), 18, UiKit.SOFT, &"title")
			continue
		var goal := track.position.x + track.size.x * clampf(float(o.want), 0.04, 0.96)
		_c.draw_colored_polygon(PackedVector2Array([Vector2(goal, track.end.y + 2.0), Vector2(goal - 7.0, track.end.y + 13.0), Vector2(goal + 7.0, track.end.y + 13.0)]), UiKit.RED)
		ReactorDials.text(_c, Vector2(mid, r.position.y + 128.0), tr(StartupLogic.position_text(o.want)), 21, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_CENTER, w - 14.0)
		var state := tr("Call it!") if urgent else (tr("Stuck!") if l.jams[i] > 0.0 else tr("Called"))
		ReactorDials.text(_c, Vector2(mid, r.position.y + 153.0), state, 15, UiKit.RED if urgent or l.jams[i] > 0.0 else UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_CENTER, w - 14.0)
		var left := clampf(float(o.left) / float(o.total), 0.0, 1.0)
		_c.draw_rect(Rect2(r.position.x + 14.0, r.end.y - 18.0, (w - 28.0) * left, 7.0), color if left > 0.3 else UiKit.ALARM)
	var y := area.end.y - 5.0
	var alone := l.crew.size() <= 1
	var text := tr("Get up with E and turn it yourself") if alone else tr("Keys 1–4 call the valve out")
	ReactorDials.text(_c, Vector2(area.get_center().x, y), KeyText.on_dark(KeyText.show(text)), 15, UiKit.MUTE, &"bold", HORIZONTAL_ALIGNMENT_CENTER, area.size.x)


# --- Meldungen --------------------------------------------------------------------------

func _draw_ticker(at: Vector2) -> void:
	if _ticker.is_empty():
		return
	var a := clampf(float(_ticker.left) / 0.4, 0.0, 1.0)
	var pop := 1.0 + 0.25 * clampf((float(_ticker.left) - TICKER_S + 0.18) / 0.18, 0.0, 1.0)
	_pill(at, _ticker.text, roundi(25 * pop), Color(_ticker.color, a), a)


func _pill(at: Vector2, text: String, size: int, bg: Color, alpha := 1.0) -> void:
	var w := ReactorDials.width_of(text, size, &"title") + 44.0
	var h := size + 22.0
	_c.draw_style_box(UiKit.box(bg, int(h * 0.5), 3, Color(UiKit.INK, alpha), 4, 0), Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)))
	ReactorDials.text(_c, at, text, size, Color(UiKit.INK, alpha), &"title")


func _draw_result(at: Vector2) -> void:
	var d := sync.result
	var ok := bool(d.ok)
	var r := Rect2(at - Vector2(300.0, 88.0), Vector2(600.0, 176.0))
	ReactorDials.panel(_c, r, UiKit.MINT_BG if ok else UiKit.ALARM_BG, 26, 8, 4)
	if ok:
		ReactorDials.text(_c, Vector2(at.x, r.position.y + 40.0), tr("The reactor is on the grid!"), 30, UiKit.INK, &"title", HORIZONTAL_ALIGNMENT_CENTER, 560.0)
		for i in 3:
			_star(Vector2(at.x + (i - 1) * 74.0, r.position.y + 96.0), 31.0, i < int(d.stars) and ReactorSync.RESULT_S - float(d.left) > 0.5 + i * 0.45)
		ReactorDials.text(_c, Vector2(at.x, r.end.y - 24.0), tr("Started in %s") % PlantNews.clock(d.seconds), 18, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 560.0)
		return
	ReactorDials.text(_c, Vector2(at.x, r.position.y + 42.0), tr("Emergency shutdown!"), 32, UiKit.RED, &"title", HORIZONTAL_ALIGNMENT_CENTER, 560.0)
	ReactorDials.text(_c, Vector2(at.x, r.position.y + 86.0), tr(String(d.reason)), 20, UiKit.INK, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 560.0)
	ReactorDials.text(_c, Vector2(at.x, r.position.y + 118.0), tr("Nothing is broken. The valley is dark for a moment."), 16, UiKit.SOFT, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 560.0)
	ReactorDials.text(_c, Vector2(at.x, r.end.y - 26.0), tr("Next try in %s") % PlantNews.clock(sync.cooling_s()), 18, UiKit.INK, &"bold", HORIZONTAL_ALIGNMENT_CENTER, 560.0)


func _star(at: Vector2, radius: float, on: bool) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 10:
		var dir := Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0)
		outer.append(at + dir * (radius + 5.0) * (1.0 if i % 2 == 0 else 0.55))
		inner.append(at + dir * radius * (1.0 if i % 2 == 0 else 0.5))
	_c.draw_colored_polygon(outer, UiKit.INK)
	_c.draw_colored_polygon(inner, UiKit.BUTTER if on else UiKit.SAND)
