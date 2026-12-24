class_name TriggerFeel
extends RefCounted
## Adaptive Trigger des DualSense. Godot kann sie nicht ansprechen, deshalb tut es unter macOS ein kleines
## eigenes Modul (addons/dualsense_triggers). Anderswo, ohne DualSense und in Testbuilds, denen das Modul
## noch fehlt, bleibt alles wirkungslos.

const MODULE := "res://addons/dualsense_triggers/dualsense_triggers.gdextension"
const CLASS := &"DualSenseTriggers"
## Was der Controller über seinen Trigger meldet (GCDualSenseAdaptiveTriggerMode und …Status)
const MODES := ["off", "resistance", "trigger break", "vibration", "rising"]
const STATES := ["no load", "pushing back", "ready", "pushing back", "snapped through", "quiet", "rattling", "ready", "pushing back", "past it"]

static var _tried := false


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


## Effekt aus TriggerModes.effect() auf L2 oder R2. false = ging nicht
static func put(right: bool, effect: Dictionary) -> bool:
	return loaded() and ClassDB.class_call_static(CLASS, &"put", right, int(effect.kind), effect.values)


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
