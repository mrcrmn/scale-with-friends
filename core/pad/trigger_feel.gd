class_name TriggerFeel
extends RefCounted
## Adaptive Trigger des DualSense. Godot kann sie nicht ansprechen, deshalb tut es unter macOS ein kleines
## eigenes Modul (addons/dualsense_triggers, in Mac-Builds legt es addons/shader_ship bei). Anderswo und ohne
## DualSense bleibt alles wirkungslos.
## Im Spiel meldet mit want() jeder, was er gerade spüren lassen will (Van, Akkuschrauber, Billard); der Wunsch verfällt
## von selbst. PadRig ruft einmal je Bild flush(), das schickt nur, was sich geändert hat.

const MODULE := "res://addons/dualsense_triggers/dualsense_triggers.gdextension"
const CLASS := &"DualSenseTriggers"
## Was der Controller über seinen Trigger meldet (GCDualSenseAdaptiveTriggerMode und …Status)
const MODES := ["off", "resistance", "trigger break", "vibration", "rising"]
const STATES := ["no load", "pushing back", "ready", "pushing back", "snapped through", "quiet", "rattling", "ready", "pushing back", "past it"]

const HOLD_S := 0.15             ## so lange gilt ein Wunsch, wenn ihn niemand erneuert
const RETRY_MS := 500            ## der Controller meldet sich nach dem Laden erst nach einem Augenblick

static var _tried := false
static var _wish := {}           ## rechts? → [Effekt, gilt bis (ms)]
static var _sent := {}           ## rechts? → was der Trigger zuletzt bekam; fehlt = frei
static var _again := 0
## Im Test: bekommt (rechts?, Effekt) statt des Controllers
static var sink := Callable()


## Gibt es das Modul hier? Lädt nichts; danach richtet sich, ob das Hauptmenü die Demo anbietet.
static func offered() -> bool:
	return OS.get_name() == "macOS" and FileAccess.file_exists(MODULE)


## Modul geladen? Beim ersten Mal wird es geholt.
static func loaded() -> bool:
	if not _tried:
		_tried = true
		if offered() and DisplayServer.get_name() != "headless":
			GDExtensionManager.load_extension(MODULE)
	return ClassDB.class_exists(CLASS)


## Ist ein DualSense da, der es kann?
static func ready() -> bool:
	return loaded() and ClassDB.class_call_static(CLASS, &"ready")


## Spürt der Spieler auf der Taste dieser Eingabe gerade Widerstand? Nur mit einem DualSense in der Hand, der es kann,
## und wenn der Regler in den Einstellungen nicht auf null steht.
static func works(action: String) -> bool:
	return InputDevice.on_pad() and InputDevice.shared().brand == PadMap.PLAYSTATION and PadMap.trigger_of(action) >= 0 \
		and FxSettings.amount(&"triggers") > 0.0 and (sink.is_valid() or ready())


## Effekt aus TriggerModes.effect() auf L2 oder R2. false = ging nicht
static func put(right: bool, effect: Dictionary) -> bool:
	return loaded() and ClassDB.class_call_static(CLASS, &"put", right, int(effect.kind), effect.values)


## Effekt für die Schultertaste, auf der diese Eingabe liegt. Ist sie umgelegt, passiert nichts.
static func want(action: String, effect: Dictionary, seconds := HOLD_S) -> void:
	var axis := PadMap.trigger_of(action)
	if axis >= 0:
		_wish[axis == JOY_AXIS_TRIGGER_RIGHT] = [effect, Time.get_ticks_msec() + int(seconds * 1000.0)]


## Einmal je Bild: Wünsche an den Controller geben. allowed = PlayStation-Pad in der Hand und kein Menü offen
static func flush(allowed: bool, now: int) -> void:
	var how := FxSettings.amount(&"triggers") if allowed else 0.0
	var free := TriggerModes.effect(&"off", 0.0, 0.0)
	for right: bool in [false, true]:
		var w: Array = _wish.get(right, [free, 0])
		var e := TriggerModes.scaled(w[0], how) if now < int(w[1]) else free
		if e == _sent.get(right, free) or now < _again:
			continue
		if sink.call(right, e) if sink.is_valid() else put(right, e):
			_sent[right] = e
		else:
			_again = now + RETRY_MS


## Der Controller ist neu oder macOS hat die Trigger gelöst (Fenster war nicht vorn): alles noch einmal schicken.
static func forget() -> void:
	_sent.clear()


static func off() -> void:
	for right: bool in [false, true]:
		put(right, {"kind": TriggerModes.Kind.OFF, "values": PackedFloat32Array()})


## Was der Controller selbst zurückmeldet: der Nachweis, dass ein Effekt angekommen ist. "" = nichts
static func report(right: bool) -> String:
	if not loaded():
		return ""
	var mode: int = ClassDB.class_call_static(CLASS, &"mode", right)
	var state: int = ClassDB.class_call_static(CLASS, &"status", right)
	if mode < 0 or mode >= MODES.size():
		return ""
	return MODES[mode] if mode == 0 or state < 0 or state >= STATES.size() else "%s, %s" % [MODES[mode], STATES[state]]
