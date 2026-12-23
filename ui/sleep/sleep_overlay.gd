class_name SleepOverlay
extends CanvasLayer
## Was man beim Schlafen sieht: oben „2 of 3 in bed“, sobald jemand liegt, dann fallen die Augen zu, die
## Nacht zieht am Garagenfenster vorbei, und am Morgen kommt die Karte. Nur Anzeige, entscheidet nichts.

const VIEW_IN := 1.25              ## s nach dem Einschlafen: Augen zu, ab hier das Fenster
const VIEW_OPEN := 0.8             ## s, in denen das Fenster aufblendet
const VIEW_CLOSE := 0.7            ## s vor dem Morgen fallen die Augen wieder zu
const WAKE := 1.1                  ## s, in denen man im Bett die Augen aufschlägt

var sleep: SleepSync
var card: MorningCard
var _lids := ColorRect.new()
var _mat := ShaderMaterial.new()
var _root := Control.new()
var _pill: PanelContainer
var _pill_text := ""
var _night: Control                ## große Uhr über dem Fenster
var _time: Label
var _day: Label
var _hidden_hud := false
var _through := false              ## schaut gerade durch das Fenster
var _opening := 0.0                ## 1 Augen zu … 0 offen, nach dem Aufwachen
var _flash := 0.0
var _report := {}                 ## wartet, bis die Augen offen sind


func _init(s: SleepSync) -> void:
	sleep = s
	name = "SleepOverlay"
	layer = 5


func _ready() -> void:
	_mat.shader = load("res://ui/sleep/eyelids.gdshader")
	_lids.material = _mat
	_lids.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids.visible = false
	add_child(_lids)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_time = UiKit.label("", 84, UiKit.PAPER, &"title")
	_day = UiKit.label("", 22, UiKit.MUTE, &"bold")
	for l: Label in [_time, _day]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", UiKit.NIGHT)
		l.add_theme_constant_override("outline_size", 14 if l == _time else 8)
	_night = UiKit.vbox(-6, [_time, _day])
	_night.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_night.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_night.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_night.offset_bottom = -44.0
	_night.visible = false
	_root.add_child(_night)


func fall_asleep() -> void:
	if is_instance_valid(card):
		card.close()                   # wer liegen blieb, hat sie vielleicht noch offen
		card = null
	_opening = 0.0
	_show_hud(false)


## Die Nacht ist vorbei oder unterbrochen.
func open_eyes() -> void:
	_opening = 1.0
	_look_through(false)
	_show_hud(true)


func show_card(report: Dictionary) -> void:
	_report = report
	if report.reason == SleepReport.ALARM:
		_flash = SleepView.RING


## Die Karte kommt, sobald die Augen halb offen sind, ersetzt die vom Vortag und geht mit dem Aufstehen.
func _keep_card() -> void:
	var lying := sleep.in_bed(sleep.me())
	if is_instance_valid(card) and (not lying or not _report.is_empty()):
		card.close()
		card = null
	if _report.is_empty() or (lying and _opening > 0.4):
		return
	if lying:
		card = MorningCard.new(sleep, _report)
		get_parent().get_parent().add_child(card)
		card.open()
	_report = {}


func _process(delta: float) -> void:
	_keep_card()
	var lapse := sleep.lapse
	_flash = maxf(_flash - delta, 0.0)
	var lids := 0.0
	if lapse:
		var left := lapse.length() - lapse.t
		if lapse.t < VIEW_IN:
			lids = smoothstep(0.0, VIEW_IN - 0.1, lapse.t)
		else:
			_look_through(true)
			lids = maxf(1.0 - smoothstep(0.0, VIEW_OPEN, lapse.t - VIEW_IN), 1.0 - smoothstep(0.0, VIEW_CLOSE, left))
		_time.text = Fmt.clock(sleep.hour())
		var clock: DayClock = sleep.world.day_night.clock
		_day.text = KeyText.on_dark(KeyText.show(Fmt.t("Day %d · E: Get up") % clock.day))
	elif _opening > 0.0:
		_opening = maxf(_opening - delta / WAKE, 0.0)
		lids = smoothstep(0.0, 1.0, _opening)
	_night.visible = _through
	sleep.view.show_time(sleep.hour())
	_lids.visible = lids > 0.001 or _flash > 0.0
	_mat.set_shader_parameter(&"lids", lids)
	_mat.set_shader_parameter(&"flash", (0.5 + 0.5 * sin(_flash * 9.0)) * minf(_flash, 1.0))
	_mat.set_shader_parameter(&"aspect", _lids.size.x / maxf(_lids.size.y, 1.0))
	_show_pill()


## „2 of 3 in bed“, solange jemand liegt und die Nacht noch nicht läuft.
func _show_pill() -> void:
	var text := ""
	var n := sleep.count()
	if sleep.lapse == null and n.x > 0 and n.y > 1:
		text = tr("%d of %d in bed") % [n.x, n.y]
	elif sleep.lapse == null and n.x > 0:
		text = tr("Good night")
	if text == _pill_text:
		return
	_pill_text = text
	if _pill:
		_pill.queue_free()
		_pill = null
	if text == "":
		return
	_pill = UiKit.pill(text, &"lilac", "sleep", 18)
	_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pill.offset_top = 14.0
	_root.add_child(_pill)


func _look_through(on: bool) -> void:
	if on == _through:
		return
	_through = on
	sleep.view.gaze(on)
	var blob: Blob = sleep.world.local_blob
	if not on and blob and blob.camera:
		blob.camera.current = true


func _show_hud(on: bool) -> void:
	var hud: Hud = sleep.world.hud
	if hud == null:
		return
	if not on and hud.visible:
		hud.visible = false
		_hidden_hud = true
	elif on and _hidden_hud:
		hud.visible = true
		_hidden_hud = false
