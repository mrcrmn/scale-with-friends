class_name MorningCard
extends CardOverlay
## „Good morning“: was über Nacht passiert ist, also Training, Einnahmen, Kosten und die wichtigsten
## Meldungen (SleepReport). Hat der Wecker geklingelt, steht der Grund ganz oben.

const WIDTH := 560
const FILL_TIME := 1.1             ## s, in denen der Trainingsbalken von gestern auf heute wächst
const DELAY := 0.5

var sleep: SleepSync
var _report: Dictionary
var _bar: UiKit.Bar
var _percent: Label
var _t := 0.0


func _init(s: SleepSync, report: Dictionary) -> void:
	super(s.world.local_blob, "MorningCard")
	sleep = s
	_report = report


func _ready() -> void:
	var ringing: bool = _report.reason == SleepReport.ALARM
	var v := _build_card(Control.PRESET_CENTER, 0, WIDTH, "status-alarm" if ringing else "sunrise", UiKit.ALARM_BG if ringing else UiKit.BUTTER_BG,
		tr("The alarm went off!") if ringing else tr("Good morning"),
		tr("Day %d, %s. You slept %s.") % [_report.day, Fmt.clock(_report.until), Fmt.duration(_report.hours)])
	var alarm: Dictionary = _report.alarm
	if not alarm.is_empty():
		var why := alarm_text(alarm)
		v.add_child(UiKit.callout("overheat" if alarm.type == &"overheat" else "breaker-tripped", why[0], why[1], &"alarm"))
	if not (_report.training as Dictionary).is_empty():
		v.add_child(_training(_report.training))
	v.add_child(UiKit.hbox(10, [
		_sum("money", UiKit.MINT_BG, tr("Income"), signed(_report.income)),
		_sum("power", UiKit.CORAL_BG, tr("Costs"), signed(-float(_report.costs))),
		_sum("app-bank", UiKit.SKY_BG, tr("In the bank"), Fmt.money(_report.cash))]))
	v.add_child(UiKit.rule())
	var news: Dictionary = _report.news
	if (news.items as Array).is_empty():
		v.add_child(UiKit.para(tr("A quiet night. Nobody called."), 15))
	for it: Dictionary in news.items:
		v.add_child(_news(it))
	if int(news.more) > 0:
		v.add_child(UiKit.para(tr("%d more on your phone") % int(news.more), 13))
	v.add_child(UiKit.button(tr("Get up"), &"primary", "", 48, _get_up))
	v.add_child(_hint(tr("E: Get up · Esc: Stay in bed")))


## [Überschrift, was zu tun ist] zum Ereignis, das alle geweckt hat
static func alarm_text(alarm: Dictionary) -> Array[String]:
	var where := String(alarm.site_name)
	if alarm.type == &"overheat":
		return [Fmt.t("Too hot: %s") % Fmt.temp(alarm.temp) if where == "" else Fmt.t("Too hot in %s: %s") % [where, Fmt.temp(alarm.temp)],
			Fmt.t("Open the door or add cooling before the cards give up.")]
	if alarm.blackout:
		return [Fmt.t("Grid outage"), Fmt.t("Reset the main breaker at the breaker box.")]
	return [Fmt.t("A breaker tripped"), Fmt.t("Everything on it is off. Reset it at the breaker box.")]


## Betrag mit Vorzeichen, aber kein „+€0“
static func signed(amount: float) -> String:
	return Fmt.money(0.0) if absf(amount) < 0.5 else Fmt.money_signed(amount)


func _training(run: Dictionary) -> Control:
	_percent = UiKit.mono(Fmt.percent(run.from), 15)
	_bar = UiKit.bar(run.from, UiKit.MINT if run.done else UiKit.LILAC, 16, [run.from] if float(run.from) > 0.0 else [])
	return UiKit.vbox(5, [UiKit.spread([UiKit.icon("app-models", 20), UiKit.line(run.name, 16)],
		[UiKit.tag(tr("Finished"), &"ok") if run.done else null, _percent]), _bar])


func _sum(icon_name: String, bg: Color, caption: String, value: String) -> Control:
	return UiKit.expand(UiKit.hbox(8, [UiKit.icon_tile(icon_name, bg, 36), UiKit.expand(UiKit.vbox(0, [UiKit.caps(caption), UiKit.mono(value, 18)]))]))


func _news(it: Dictionary) -> Control:
	return UiKit.hbox(10, [UiKit.icon(UiKit.level_icon(it.level), 22), UiKit.expand(UiKit.vbox(0, [
		UiKit.line(it.title, 15), UiKit.line(it.body, 13, UiKit.SOFT, &"body") if String(it.body) != "" else null]))])


func _process(delta: float) -> void:
	_t += delta
	if _bar:
		var run: Dictionary = _report.training
		var at := lerpf(run.from, run.to, ease(clampf((_t - DELAY) / FILL_TIME, 0.0, 1.0), 0.4))
		_bar.fraction = at
		_percent.text = Fmt.percent(at)


func _get_up() -> void:
	close()
	sleep.request_rise()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_get_up()
		return
	super(event)
