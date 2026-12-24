class_name Hud
extends CanvasLayer
## Spieler-HUD: Fadenkreuz, Hinweistext, Hotbar, Gewicht, Uhrzeit, Tacho und kurze Meldungen.
## Zeichnet alles selbst (kein Szenenbaum nötig) und nimmt das Minigame-Overlay auf.

const SLOT := 60.0
const GAP := 8.0
const ICON := 34.0
const TOAST_TIME := 4.0
const DRUNK_NAMES: Array[String] = ["Sober", "Buzzed", "Tipsy", "Wasted"]   ## je Tipsy.Stage

var blob: Blob
var world: Node
var minigame: MinigameOverlay

## Icon des Wegmarkers je Ziel (GoalGuide)
const WAYPOINT_ICONS := {
	&"laptop": "laptop", &"rack": "server", &"server": "server", &"gpu": "gpu",
	&"server_crate": "package", &"gpu_crate": "package", &"cutter": "cutter", &"parcel": "package", &"pickup": "car", &"rack_spot": "drill", &"shovels": "shovel", &"breaker": "breaker-tripped", &"door": "overheat", &"pizza": "pizza", &"robotaxi": "robotaxi",
}

var _canvas: Control
var _toasts: Array = []   ## [{text, t, color}]
var _goal_age := 10.0     ## Sekunden seit dem letzten Schrittwechsel (Einblendung der Zielkarte)
var _goal_key := ""
var _keys := StarterKeys.new()
var _training := TrainingBar.new()
var _jump := JumpReadout.new()
var _darts := DartReadout.new()
var _archery := ArcheryReadout.new()
var _boat := BoatReadout.new()
var _fishing := FishReadout.new()


func _init(owner_blob: Blob, game_world: Node) -> void:
	blob = owner_blob
	world = game_world
	name = "Hud"
	layer = 5


func _ready() -> void:
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)


func toast(text: String, color := Palette.WHITE) -> void:
	_toasts.append({"text": text, "t": TOAST_TIME, "color": color})
	if _toasts.size() > 4:
		_toasts.pop_front()


## Öffnet ein Minigame; es gibt immer nur eins.
func open_minigame(overlay: MinigameOverlay) -> void:
	close_minigame()
	minigame = overlay
	add_child(overlay)


func close_minigame() -> void:
	if minigame and is_instance_valid(minigame):
		minigame.queue_free()
	minigame = null


func _process(delta: float) -> void:
	_goal_age += delta
	var g := _goals()
	if g:
		var key := "%s|%s|%s" % [g.step.get("step", 0), g.goal.get("target", &""), g.goal.get("head", "")]
		if key != _goal_key:
			_goal_key = key
			_goal_age = 0.0
	if visible and blob and is_instance_valid(blob) and InputDevice.grabbed():
		_keys.note(_key_state(), func(a: String) -> bool: return Input.is_action_pressed(a), delta)
	for t: Dictionary in _toasts:
		t.t -= delta
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return t.t > 0.0)
	_canvas.queue_redraw()


func _goals() -> GoalTracker:
	return world.get("goals") if world else null


func _draw_hud() -> void:
	if blob == null or not is_instance_valid(blob):
		return
	var c := _canvas
	var size := c.size
	var font := UiKit.font(&"bold")
	var in_game := minigame != null and is_instance_valid(minigame)
	var afloat := blob.aboard.active()
	var driving := blob.vehicle != null or afloat
	var on_map := blob.vehicle != null and blob.nav_zoom.open      # Kamera direkt vor dem Navi
	var lying := blob.sleep.active()                    # im Bett: kein Ziel, Hinweis unten

	# Fadenkreuz: kleiner Punkt, bei Ziel ein Ring
	if not in_game and not blob.is_ragdoll() and not driving and not lying:
		var mid := size * 0.5
		var hand := blob.board_hand
		if blob.archer and blob.archer.holds():
			pass                                      # Visier zeichnet ArcheryReadout
		elif hand and hand.aiming():
			_draw_wipe_ring(c, mid, hand.progress)   # Zielpunkt liegt auf dem Board
		elif blob.darts and blob.darts.aiming():
			pass                                     # der Zielpunkt schwankt auf der Scheibe
		elif blob.focus:
			c.draw_arc(mid, 9.0, 0.0, TAU, 24, Color(Palette.WHITE, 0.95), 3.0, true)
			c.draw_arc(mid, 11.0, 0.0, TAU, 24, Color(Palette.INK, 0.35), 1.5, true)
		else:
			c.draw_circle(mid, 3.5, Color(Palette.INK, 0.4))
			c.draw_circle(mid, 2.5, Color(Palette.WHITE, 0.9))

	# Hinweistext unter dem Fadenkreuz; im Van klein über der Hotbar, damit die Straße frei bleibt
	if not in_game and blob.prompt != "" and not (blob.board_hand and blob.board_hand.quiet()) and not (blob.darts and blob.darts.quiet()):
		if on_map:
			_pill(c, font, Vector2(size.x * 0.5, size.y - 24.0), blob.prompt, 15, Color(Palette.WHITE, 0.85))
		elif driving or lying:
			_pill(c, font, Vector2(size.x * 0.5, size.y - SLOT - 52.0), blob.prompt, 15, Color(Palette.WHITE, 0.78))
		else:
			var at := Vector2(size.x * 0.5, size.y * 0.5 + 58)
			_pill(c, font, at, blob.prompt, 20, Color(Palette.WHITE, 0.92))
			if is_instance_valid(blob.focus) and blob.focus.has_method("hold_progress"):
				_hold_bar(c, at, blob.focus.hold_progress())

	if not in_game and blob.rescue_hint != "":
		_draw_rescue(c, font, Vector2(size.x * 0.5, size.y - (64.0 if on_map else SLOT + 108.0)))

	if not in_game and not on_map:
		_draw_waypoint(c, font, size)
		var below := _draw_goal(c, size)
		if not lying:
			_draw_keys(c, below)
		_draw_hotbar(c, font, size)
		_draw_status(c, font, size)
		_draw_gas(c, font, size)
		_draw_tipsy(c, font, size)
	if afloat:
		_boat.draw(c, blob.aboard.boat, blob.look_yaw)
	elif driving and not on_map and blob.vehicle.has_method("km_h"):
		_draw_speedo(c, font, size)

	# Meldungen oben mittig
	var y := 64.0
	for t: Dictionary in _toasts:
		var a := clampf(t.t / 0.5, 0.0, 1.0)
		_pill(c, font, Vector2(size.x * 0.5, y), t.text, 20, Color(t.color, 0.95 * a), Color(Palette.INK, a))
		y += 46.0

	# Uhrzeit oben rechts, darunter Geld, Strom und Temperatur
	var dn = world.get("day_night") if world else null
	if dn and dn.clock and not on_map:
		var txt := Fmt.t("Day %d · %s") % [dn.clock.day, dn.clock.clock_text()]
		_icon_pill(c, font, size.x - 24.0, 34.0, "clock", txt, Color(Palette.WHITE, 0.85))
	if not in_game and not on_map:
		_draw_vitals(c, font, size)
		_training.draw(c, BenchView.hud(Game.snapshot()), get_process_delta_time())
		if world and world.get("jump"):
			_jump.draw(c, world.jump.readout(), get_process_delta_time())
		if world and world.get("darts"):
			_darts.draw(c, world.darts)
		if world and world.get("archery"):
			_archery.draw(c, world.archery.readout(), get_process_delta_time(), _toasts.size())
		if blob.angler:
			_fishing.draw(c, blob.angler.readout(), get_process_delta_time(), _toasts.size())


## Van hängt fest: Hinweis auf R, beim Halten füllt sich ein Balken darunter.
func _draw_rescue(c: Control, font: Font, at: Vector2) -> void:
	_pill(c, font, at, blob.rescue_hint, 17, Color(UiKit.BUTTER, 0.95))
	_hold_bar(c, at, blob.rescue_key.progress())


## Balken unter einem Hinweis, solange eine Taste gehalten wird.
func _hold_bar(c: Control, at: Vector2, p: float) -> void:
	if p > 0.0:
		var r := Rect2(at + Vector2(-90.0, 24.0), Vector2(180.0, 10.0))
		c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.95), 5, 2, UiKit.INK, 0, 0), r)
		c.draw_style_box(UiKit.box(UiKit.MINT, 5, 2, UiKit.INK, 0, 0), Rect2(r.position, Vector2(maxf(r.size.x * p, 10.0), r.size.y)))


## Whiteboard: E halten füllt den Ring, dann ist alles weg.
func _draw_wipe_ring(c: Control, mid: Vector2, progress: float) -> void:
	if progress <= BoardHand.HOLD_SHOW:
		return
	c.draw_arc(mid, 26.0, 0.0, TAU, 40, Color(Palette.INK, 0.35), 8.0, true)
	c.draw_arc(mid, 26.0, 0.0, TAU, 40, Color(Palette.WHITE, 0.85), 5.0, true)
	c.draw_arc(mid, 26.0, -PI * 0.5, -PI * 0.5 + TAU * minf(progress, 1.0), 40, UiKit.BUTTER, 5.0, true)


func _draw_hotbar(c: Control, font: Font, size: Vector2) -> void:
	var inv := blob.inventory
	var n := inv.hotbar.size()
	var w := n * SLOT + (n - 1) * GAP
	var x0 := (size.x - w) * 0.5
	var y0 := size.y - SLOT - 24.0
	var mono := UiKit.font(&"mono")
	for i in n:
		var r := Rect2(Vector2(x0 + i * (SLOT + GAP), y0), Vector2(SLOT, SLOT))
		var sel := i == inv.selected
		var it: ItemInstance = inv.hotbar[i]
		# Gewählter Platz hebt sich leicht an und wird buttergelb
		if sel:
			r.position.y -= 4.0
		var bg := UiKit.BUTTER if sel else Color(UiKit.PAPER, 0.95 if it else 0.72)
		c.draw_style_box(UiKit.box(bg, 14, 3 if sel else 2, UiKit.INK, 5 if sel else 4, 0), r)
		if it:
			var tex: Texture2D = UiKit.icon_tex(it.data.icon, int(ICON)) if it.data.icon != "" else null
			if tex:
				var ir := Rect2(r.get_center() - Vector2(ICON, ICON) * 0.5, Vector2(ICON, ICON))
				c.draw_texture_rect(tex, ir, false)
				# Grafikkarten teilen sich ein Icon: ein Streifen in ihrer Farbe unterscheidet sie
				if it.data is HardwareData and (it.data as HardwareData).hardware_kind == &"gpu":
					c.draw_style_box(UiKit.box(it.data.color, 3, 1, UiKit.INK, 0, 0), Rect2(r.position + Vector2(12, SLOT - 13), Vector2(SLOT - 24, 7)))
			else:
				# Ersatz ohne Icon: Farbfeld mit Kurzname
				c.draw_style_box(UiKit.box(it.data.color, 10, 2, UiKit.INK, 0, 0), Rect2(r.position + Vector2(12, 10), Vector2(SLOT - 24, SLOT - 30)))
				c.draw_string(font, r.position + Vector2(0, SLOT - 6), _short(it.data.display_name), HORIZONTAL_ALIGNMENT_CENTER, SLOT, 11, UiKit.INK)
		if it and it.data is BoostData:
			_draw_dots(c, r, (it.data as BoostData).puffs, (it.data as BoostData).puffs_left(it), UiKit.MINT)
		elif it and it.data is DrinkData:
			_draw_dots(c, r, (it.data as DrinkData).sips, (it.data as DrinkData).sips_left(it), UiKit.BUTTER)
		if it and it.unpaid() != &"":
			c.draw_style_box(UiKit.box(Palette.LED_RED, 6, 2, UiKit.INK, 0, 0), Rect2(r.end.x - 20.0, r.position.y + 6.0, 13.0, 13.0))   # rotes Etikett der Warensicherung
		if not InputDevice.on_pad():
			c.draw_string(mono, r.position + Vector2(7, 16), KeyText.of("slot_%d" % (i + 1), str(i + 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.SOFT)
	if InputDevice.on_pad():
		# Mit dem Pad blättert man: beide Schultertasten links neben der Leiste
		var left := x0 - 14.0
		for k: String in ["slot_next", "slot_prev"]:
			var knob := KeyText.of(k, "")
			left -= KeyCap.wide(knob)
			_cap(c, font, Vector2(left, y0 + SLOT * 0.5 - 14.0), knob)
			left -= 4.0
	# Name des gewählten Gegenstands über der Leiste
	var sel_it := inv.selected_item()
	if sel_it:
		var label := tr(sel_it.data.display_name)
		if sel_it.data is BoostData and blob.carried == null and blob.gas.can_start():
			label += " · " + tr("LMB: Inhale")
		elif sel_it.data is DrinkData and blob.carried == null and blob.vehicle == null:
			label += " · " + tr("LMB: Drink")
		if sel_it.unpaid() != &"":
			label += " · " + tr("not paid yet")
		_pill(c, font, Vector2(size.x * 0.5, y0 - 30), label, 16, Color(UiKit.PAPER, 0.95))
	# Rucksack rechts neben der Leiste
	var bp := inv.backpack_weight()
	if bp > 0.0:
		var t := Fmt.t("Backpack %s/%s kg") % [_kg(bp), _kg(inv.backpack_max_kg)]
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 32.0
		_pill(c, font, Vector2(x0 + w + 18 + tw * 0.5, y0 + SLOT * 0.5), t, 16, Color(Palette.WHITE, 0.8))


func _draw_status(c: Control, font: Font, size: Vector2) -> void:
	if blob.carried == null or blob.carry == null:
		return
	var ratio := blob.carry.load_ratio()
	var col := Palette.LED_GREEN if ratio < 0.5 else (Palette.LED_YELLOW if ratio < 0.85 else Palette.LED_RED)
	var who := tr("solo") if blob.carry.carriers <= 1 else tr("%d carrying") % blob.carry.carriers
	var boxes := PizzaStack.boxes(blob.carried)
	var what := tr(blob.carried.data.display_name) if boxes == 1 else tr("%d pizzas") % boxes
	var txt := "%s · %s kg · %s" % [what, _kg(blob.carry.weight_kg * boxes), who]
	if blob.carried.is_unpaid():
		txt += " · " + tr("not paid yet")
	var at := Vector2(size.x * 0.5, size.y - SLOT - 92)
	_pill(c, font, at, txt, 18, Color(Palette.WHITE, 0.9))
	var bar := Rect2(at + Vector2(-90, 20), Vector2(180, 8))
	c.draw_style_box(UiTheme.box(Color(Palette.INK, 0.25), 4, 0), bar)
	c.draw_style_box(UiTheme.box(col, 4, 0), Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.03, 1.0), 8)))


## Züge in der Flasche oder Schlucke im Glas als kleine Punkte am unteren Rand des Platzes.
func _draw_dots(c: Control, r: Rect2, total: int, left: int, col: Color) -> void:
	for i in total:
		var at := Vector2(r.get_center().x + (i - (total - 1) * 0.5) * 11.0, r.end.y - 8.0)
		c.draw_circle(at, 4.5, UiKit.INK)
		c.draw_circle(at, 3.0, col if i < left else UiKit.PAPER)


## Lachgas wirkt: Icon und Balken mit der Restzeit rechts neben der Hotbar, blinkt kurz vor Schluss.
func _draw_gas(c: Control, font: Font, size: Vector2) -> void:
	var gas := blob.gas
	if not gas.active() and not gas.inhaling():
		return
	var share := gas.rest() if gas.active() else 1.0
	var blink := gas.ending() and fmod(gas.left, 0.5) < 0.25
	var n := blob.inventory.hotbar.size()
	var x := size.x * 0.5 + (n * SLOT + (n - 1) * GAP) * 0.5 + 18.0
	var r := Rect2(x, size.y - SLOT - 24.0, 190.0, SLOT)
	if blob.inventory.backpack_weight() > 0.0:
		r.position.y -= SLOT + 10.0
	c.draw_style_box(UiKit.box(UiKit.ALARM_BG if blink else Color(UiKit.PAPER, 0.95), 14, 2, UiKit.INK, 4, 0), r)
	var icon := UiKit.icon_tex("laughing-gas", int(ICON))
	if icon:
		c.draw_texture_rect(icon, Rect2(r.position + Vector2(9, 13), Vector2(ICON, ICON)), false)
	var x0 := r.position.x + 52.0
	var text := tr("%d× speed · %d× strength") % [roundi(gas.speed_factor), roundi(gas.strength_factor)]
	c.draw_string(font, Vector2(x0, r.position.y + 25.0), tr("Breathe in …") if gas.inhaling() else text, HORIZONTAL_ALIGNMENT_LEFT, 132, 12, UiKit.INK)
	var bar := Rect2(x0, r.position.y + 35.0, 126.0, 10.0)
	c.draw_style_box(UiKit.box(Color(UiKit.INK, 0.15), 5, 0, UiKit.INK, 0, 0), bar)
	c.draw_style_box(UiKit.box(UiKit.ALARM if gas.ending() else UiKit.MINT, 5, 0, UiKit.INK, 0, 0), Rect2(bar.position, Vector2(maxf(bar.size.x * share, 10.0), bar.size.y)))


## Rausch: Stufe und Pegel rechts neben der Hotbar, bei Lachgas eine Zeile höher.
func _draw_tipsy(c: Control, font: Font, size: Vector2) -> void:
	var t := blob.tipsy
	if t.level < 0.03 and t.stage == Tipsy.Stage.SOBER:
		return
	var n := blob.inventory.hotbar.size()
	var r := Rect2(size.x * 0.5 + (n * SLOT + (n - 1) * GAP) * 0.5 + 18.0, size.y - SLOT - 24.0, 190.0, SLOT)
	for above: bool in [blob.inventory.backpack_weight() > 0.0, blob.gas.active() or blob.gas.inhaling()]:
		if above:
			r.position.y -= SLOT + 10.0
	c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.95), 14, 2, UiKit.INK, 4, 0), r)
	c.draw_texture_rect(UiKit.icon_tex("beer", int(ICON)), Rect2(r.position + Vector2(9, 13), Vector2(ICON, ICON)), false)
	var x0 := r.position.x + 52.0
	c.draw_string(font, Vector2(x0, r.position.y + 25.0), tr(DRUNK_NAMES[t.stage]), HORIZONTAL_ALIGNMENT_LEFT, 132, 12, UiKit.INK)
	var bar := Rect2(x0, r.position.y + 35.0, 126.0, 10.0)
	c.draw_style_box(UiKit.box(Color(UiKit.INK, 0.15), 5, 0, UiKit.INK, 0, 0), bar)
	var col := UiKit.ALARM if t.stage == Tipsy.Stage.WASTED else UiKit.BUTTER
	c.draw_style_box(UiKit.box(col, 5, 0, UiKit.INK, 0, 0), Rect2(bar.position, Vector2(maxf(bar.size.x * clampf(t.level, 0.0, 1.0), 10.0), bar.size.y)))


func _draw_speedo(c: Control, font: Font, size: Vector2) -> void:
	var k: Van = blob.vehicle
	var at := Vector2(size.x - 120, size.y - 110)
	c.draw_circle(at, 70.0, Color(Palette.WHITE, 0.85))
	c.draw_arc(at, 60.0, PI * 0.75, PI * 2.25, 40, Color(Palette.INK, 0.2), 8.0, true)
	var v := absf(k.km_h())
	var f := clampf(v / 150.0, 0.0, 1.0)
	c.draw_arc(at, 60.0, PI * 0.75, PI * 0.75 + f * PI * 1.5, 40, Palette.SHOP_SIGN, 8.0, true)
	c.draw_string(font, at + Vector2(-70, 10), str(roundi(v)), HORIZONTAL_ALIGNMENT_CENTER, 140, 34, Palette.INK)
	var g := "R" if k.gear < 0 else str(k.gear)
	c.draw_string(font, at + Vector2(-70, 36), "km/h · %s" % g, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, Color(Palette.INK, 0.7))


## Zielkarte oben links: nächster Schritt mit Titel und Hinweis (Daten aus GoalTracker).
## Gibt die Unterkante der Karte zurück, damit die Tastenhilfe darunter anschließt.
func _draw_goal(c: Control, size: Vector2) -> float:
	var g := _goals()
	if g == null or g.step.is_empty():
		return 24.0
	var goal: Dictionary = g.goal
	var urgent := bool(goal.get("urgent", false))
	var done := bool(g.step.get("done", false))
	var title: String = goal.get("title", "")
	if title == "":
		title = g.step.get("title", "")
	var hint: String = KeyText.show(goal.get("hint", ""))
	var bold := UiKit.font(&"bold")
	var body := UiKit.font(&"body")
	var w := clampf(size.x * 0.27, 300.0, 400.0)
	var inner := w - 36.0
	var head: String = goal.head if goal.has("head") else Fmt.t("Urgent") if urgent else (Fmt.t("Goal reached") if done
		else Fmt.t("Next step · %d of %d") % [int(g.step.step), int(g.step.total)])
	var title_h := bold.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, inner, 21).y
	var hint_h := body.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, inner, 15).y if hint != "" else 0.0
	var h := 18.0 + 18.0 + 6.0 + title_h + (6.0 + hint_h if hint != "" else 0.0) + 16.0
	var progress := -1.0 if urgent else float(goal.get("progress", g.step.get("progress", -1.0)))
	if progress >= 0.0:
		h += 18.0
	# Neuer Schritt: Karte rutscht kurz von links herein
	var slide := (1.0 - clampf(_goal_age / 0.35, 0.0, 1.0))
	var r := Rect2(Vector2(24.0 - slide * (w + 30.0), 24.0), Vector2(w, h))
	var bg := UiKit.ALARM_BG if urgent else Color(UiKit.PAPER, 0.96)
	c.draw_style_box(UiKit.box(bg, 16, 2, UiKit.INK, 4, 0), r)
	# Farbiger Streifen links zeigt die Dringlichkeit
	var stripe := UiKit.ALARM if urgent else (UiKit.MINT if done else UiKit.BUTTER)
	c.draw_style_box(UiKit.box(stripe, 4, 0, UiKit.INK, 0, 0), Rect2(r.position + Vector2(8, 10), Vector2(6, h - 20)))
	var x := r.position.x + 24.0
	var y := r.position.y + 18.0
	var icon := UiKit.icon_tex("status-alarm" if urgent else String(goal.target) if goal.has("head") else "goal", 18)
	if icon:
		c.draw_texture_rect(icon, Rect2(Vector2(x, y - 1.0), Vector2(18, 18)), false)
	c.draw_string(bold, Vector2(x + 24.0, y + 13.0), head.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, inner - 24.0, 12,
		UiKit.RED if urgent else UiKit.SOFT)
	y += 18.0 + 6.0
	c.draw_multiline_string(bold, Vector2(x, y + 19.0), title, HORIZONTAL_ALIGNMENT_LEFT, inner, 21, -1, UiKit.INK)
	y += title_h
	if hint != "":
		c.draw_multiline_string(body, Vector2(x, y + 6.0 + 14.0), hint, HORIZONTAL_ALIGNMENT_LEFT, inner, 15, -1, UiKit.SOFT)
	if progress >= 0.0:
		var track := Rect2(Vector2(x, r.end.y - 24.0), Vector2(inner - 6.0, 10.0))
		c.draw_style_box(UiKit.box(UiKit.CREAM, 5, 2, UiKit.INK, 0, 0), track)
		var fill := Rect2(track.position, Vector2(maxf(track.size.x * clampf(progress, 0.0, 1.0), 10.0), track.size.y))
		c.draw_style_box(UiKit.box(UiKit.CORAL if goal.has("head") else UiKit.LILAC, 5, 2, UiKit.INK, 0, 0), fill)
	return r.end.y


## Was man gerade tut, für die Tastenhilfe
func _key_state() -> Dictionary:
	var g := _goals()
	var held := blob.inventory.selected_item()
	return {"step": int(g.step.get("step", 1)) if g else 1, "in_van": blob.vehicle != null, "afloat": blob.aboard.active(),
		"driver": blob.vehicle != null and blob.vehicle.local_driver == blob or blob.aboard.steers(), "focus": blob.focus != null,
		"carrying": blob.carried != null,
		"has_items": blob.inventory.hotbar.any(func(i: ItemInstance) -> bool: return i != null),
		"tool_ready": held != null and held.data is ToolData}


## Tastenhilfe unter der Zielkarte: Kappe mit Taste, daneben, was sie tut.
func _draw_keys(c: Control, top: float) -> void:
	var bold := UiKit.font(&"bold")
	var body := UiKit.font(&"body")
	var y := top + 16.0
	for row: Dictionary in _keys.rows(_key_state()):
		var x := 24.0
		for k: String in KeyText.caps(row.keys):
			x += _cap(c, bold, Vector2(x, y), k) + 4.0
		var text := Fmt.t(row.text)
		var tw := body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.82), 9, 0, UiKit.INK, 0, 0), Rect2(Vector2(x + 2.0, y + 1.0), Vector2(tw + 16.0, 26.0)))
		c.draw_string(body, Vector2(x + 10.0, y + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.INK)
		y += 36.0


## Eine Tastenkappe mit der linken oberen Ecke bei at; gibt ihre Breite zurück.
func _cap(c: Control, font: Font, at: Vector2, key: String) -> float:
	var w := KeyCap.wide(key)
	if KeyCap.paint_icon(c, at + Vector2(w * 0.5, 14.0), key):
		return w
	c.draw_style_box(UiKit.box(UiKit.PAPER, 7, 2, UiKit.INK, 3, 0), Rect2(at, Vector2(w, 28.0)))
	c.draw_string(font, at + Vector2(0, 19.0), key, HORIZONTAL_ALIGNMENT_CENTER, w, 14, UiKit.INK)
	return w


## Wegmarker für das Ziel des nächsten Schritts und für angekommene Lieferungen.
func _draw_waypoint(c: Control, font: Font, size: Vector2) -> void:
	var g := _goals()
	if g == null:
		return
	if g.point != Vector3.INF:
		var urgent := bool(g.goal.get("urgent", false))
		_marker(c, font, size, g.point, WAYPOINT_ICONS.get(g.goal.get("target", &""), "waypoint"),
			UiKit.ALARM if urgent else UiKit.BUTTER)
	for d: Dictionary in g.deliveries:
		var p: Vector3 = d.pos
		if g.point != Vector3.INF and p.distance_to(g.point) < 4.0:
			continue   # Das Ziel zeigt schon hierher
		_marker(c, font, size, p, "car" if bool(d.pickup) else "package", UiKit.SKY)


## Ein Marker: schwebt über dem Punkt; liegt er außerhalb des Bildes, klebt er am Rand und zeigt hin.
func _marker(c: Control, font: Font, size: Vector2, point: Vector3, icon_name: String, col: Color) -> void:
	var cam := c.get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := blob.global_position.distance_to(point)
	if dist < 1.7:
		return
	var behind := cam.is_position_behind(point)
	var sp := cam.unproject_position(point)
	var center := size * 0.5
	var margin := Vector2(70.0, 90.0)
	var inside := not behind and Rect2(margin, size - margin * 2.0).has_point(sp)
	var t := Time.get_ticks_msec() / 1000.0
	var dist_text := RoadBuilder.distance_text(dist)
	if inside:
		var at := sp + Vector2(0, -26.0 + sin(t * 3.2) * 4.0)
		var tip := PackedVector2Array([at + Vector2(-9, 15), at + Vector2(9, 15), at + Vector2(0, 28)])
		c.draw_colored_polygon(tip, UiKit.INK)
		_badge(c, at, icon_name, col)
		_pill(c, font, at + Vector2(0, 50), dist_text, 14, Color(UiKit.PAPER, 0.9))
		return
	# Am Rand: Richtung vom Bildmittelpunkt aus, hinter der Kamera gespiegelt
	var d := sp - center
	if behind:
		d = -d
	if d.length() < 1.0:
		d = Vector2(0, 1)
	var half := center - margin
	var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	var at := center + d * k
	var dir := d.normalized()
	var side := dir.orthogonal()
	var arrow := PackedVector2Array([at + dir * 34.0, at + dir * 22.0 + side * 10.0, at + dir * 22.0 - side * 10.0])
	c.draw_colored_polygon(arrow, UiKit.INK)
	_badge(c, at, icon_name, col)
	_pill(c, font, at - dir * 44.0, dist_text, 14, Color(UiKit.PAPER, 0.9))


## Runde Scheibe mit Icon
func _badge(c: Control, at: Vector2, icon_name: String, col: Color) -> void:
	c.draw_circle(at, 21.0, UiKit.INK)
	c.draw_circle(at, 18.5, col)
	var icon := UiKit.icon_tex(icon_name)
	if icon:
		c.draw_texture_rect(icon, Rect2(at - Vector2(12, 12), Vector2(24, 24)), false)


## Geld, Stromlast und Garagentemperatur unter der Uhr (Werte aus der Simulation).
func _draw_vitals(c: Control, font: Font, size: Vector2) -> void:
	var snap := Game.snapshot()
	var st: Dictionary = snap.get("stats", {})
	if st.is_empty():
		return
	var tripped := AppViews.any_tripped(snap)
	var temp := float(st.get("temp", 20.0))
	var temp_bg := Color(Palette.WHITE, 0.85)
	if temp >= Cooling.THROTTLE_FULL:
		temp_bg = UiKit.ALARM_BG
	elif temp >= Cooling.THROTTLE_START:
		temp_bg = UiKit.BUTTER_BG
	var x := size.x - 24.0
	var y := 80.0
	x = _icon_pill(c, font, x, y, "temperature", "%d °C" % roundi(temp), temp_bg) - 8.0
	var kw := float(st.get("power_kw", 0.0))
	var power_txt := tr("Power out") if tripped else "%s kW" % ("%.1f" % kw).replace(".", ",")
	x = _icon_pill(c, font, x, y, "breaker-tripped" if tripped else "power", power_txt,
		UiKit.ALARM_BG if tripped else Color(Palette.WHITE, 0.85)) - 8.0
	var cash := float(st.get("cash", 0.0))
	x = _icon_pill(c, font, x, y, "money", Fmt.money_short(Fx.count_cash(cash)), UiKit.ALARM_BG if cash < 0.0 else Color(Palette.WHITE, 0.85))
	Fx.cash_spot(Vector2(x + 22.0, y))


## Pille mit Icon, rechtsbündig an right_x; gibt die linke Kante zurück.
func _icon_pill(c: Control, font: Font, right_x: float, y: float, icon: String, text: String, bg: Color) -> float:
	var fs := 17
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := tw + 32.0 + 24.0
	var h := fs + 16.0
	var r := Rect2(Vector2(right_x - w, y - h * 0.5), Vector2(w, h))
	c.draw_style_box(UiKit.box(bg, int(h * 0.5), 2, Color(UiKit.INK, bg.a), 3, 0), r)
	var tex := UiKit.icon_tex(icon, 20)
	if tex:
		c.draw_texture_rect(tex, Rect2(Vector2(r.position.x + 12.0, y - 10.0), Vector2(20, 20)), false)
	c.draw_string(font, Vector2(r.position.x + 38.0, y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK)
	return r.position.x


## Text in einer runden Pille, zentriert auf at.
func _pill(c: Control, font: Font, at: Vector2, text: String, fs: int, bg: Color, fg := Palette.INK) -> void:
	text = KeyText.show(text)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 32.0
	var h := fs + 16.0
	c.draw_style_box(UiKit.box(bg, int(h * 0.5), 2, Color(UiKit.INK, bg.a), 3, 0), Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)))
	c.draw_string(font, Vector2(at.x - w * 0.5, at.y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, fg)


static func _short(name_text: String) -> String:
	var first := name_text.split(" ")[0]
	return first if first.length() <= 9 else first.substr(0, 8) + "."


static func _kg(v: float) -> String:
	return ("%.1f" % v).replace(".", ",").trim_suffix(",0")
