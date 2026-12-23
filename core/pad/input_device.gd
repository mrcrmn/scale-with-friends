class_name InputDevice
extends RefCounted
## Womit gerade gespielt wird: Tastatur und Maus oder ein Gamepad, und welches. Es zählt das zuletzt
## benutzte Gerät; ein driftender Stick oder eine zitternde Maus schalten nicht um. Ohne Nodes,
## gefüttert von PadRig.

signal changed

const STICK_WAKE := 0.5       ## so weit muss ein Stick oder eine Schultertaste ausschlagen
const MOUSE_WAKE := 24.0      ## so weit muss die Maus in MOUSE_WINDOW kommen (Pixel)
const MOUSE_WINDOW := 0.3
## Mancher Treiber meldet das Touchpad zugleich als Maus: So lange nach seinem Klick zählt sie nicht.
const TOUCH_QUIET := 0.4
## Gerätenummer der Maus-Ereignisse, die PadRig selbst schickt: zählen nicht als Maus und lösen „use“ nicht aus
const OWN := -7

static var _shared: InputDevice
## Merker für Läufe ohne eingefangene Maus (headless, Bildschirmfoto), siehe grab()
static var _grabbed := false

var pad := false                       ## Gamepad zuletzt benutzt?
var id := 0                            ## Gerätenummer des zuletzt benutzten Pads
var brand := PadMap.PLAYSTATION
var forced := &""                      ## --pad: Marke fest, bleibt beim Gamepad
## (Gerätenummer) -> {name, vendor}; im Test ersetzt
var describe: Callable = _describe
var _way := 0.0
var _way_since := -1.0
var _touched := -1.0


static func shared() -> InputDevice:
	if _shared == null:
		_shared = InputDevice.new()
		var want := String(_arg(&"pad", ""))
		if want != "":
			_shared.force(PadMap.XBOX if want == "xbox" else PadMap.PLAYSTATION)
	return _shared


## Kurzform für alle, die nur wissen wollen, ob ein Pad in der Hand liegt.
static func on_pad() -> bool:
	return shared().pad


## Maus einfangen oder freigeben. Headless und beim Bildschirmfoto bleibt es beim Merker, damit der
## Lauf niemandem die Maus wegnimmt.
static func grab(on: bool) -> void:
	_grabbed = on
	if not _quiet():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Steuert die Maus gerade den Blick (true) oder einen Zeiger (false)?
static func grabbed() -> bool:
	return _grabbed if _quiet() else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


static func _quiet() -> bool:
	return DisplayServer.get_name() == "headless" or String(_arg(&"screenshot_path", "")) != ""


## Startargument über den Baum statt über den Namen Args: Werkzeuge, die ohne Autoloads übersetzt
## werden (tools/build_map.gd), laden diese Klasse über UiKit mit.
static func _arg(key: StringName, otherwise: Variant) -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	var args := tree.root.get_node_or_null(^"Args") if tree else null
	return args.get(key) if args else otherwise


func force(as_brand: StringName) -> void:
	forced = as_brand
	brand = as_brand
	pad = true


## Meldet ein Ereignis; true, wenn dadurch das Gerät oder die Marke gewechselt hat.
func note(event: InputEvent, now: float) -> bool:
	if event is InputEventJoypadButton:
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_TOUCHPAD:
			_touched = now
		return _to_pad(event.device) if event.is_pressed() else false
	if event is InputEventJoypadMotion:
		return _to_pad(event.device) if absf((event as InputEventJoypadMotion).axis_value) >= STICK_WAKE else false
	if event is InputEventKey:
		return _to_keys() if event.is_pressed() and not event.is_echo() else false
	if _touched >= 0.0 and now - _touched < TOUCH_QUIET:
		return false
	if event.device == OWN:
		return false
	if event is InputEventMouseButton:
		return _to_keys() if event.is_pressed() else false
	if event is InputEventMouseMotion:
		if now - _way_since > MOUSE_WINDOW:
			_way_since = now
			_way = 0.0
		_way += (event as InputEventMouseMotion).relative.length()
		return _to_keys() if _way >= MOUSE_WAKE else false
	return false


## Pad abgesteckt: Lag es in der Hand, gilt wieder die Tastatur. true, wenn es das benutzte war.
func unplug(device: int) -> bool:
	return device == id and _to_keys()


func right_stick() -> Vector2:
	return _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)


func left_stick() -> Vector2:
	return _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)


## 0–1, wie weit eine Schultertaste gedrückt ist
func trigger(axis: JoyAxis) -> float:
	return clampf(Input.get_joy_axis(id, axis), 0.0, 1.0) if pad else 0.0


func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	return Vector2(Input.get_joy_axis(id, x), Input.get_joy_axis(id, y)) if pad else Vector2.ZERO


func _to_pad(device: int) -> bool:
	if pad and device == id:
		return false
	id = device
	var was := [pad, brand]
	pad = true
	if forced == &"":
		var info: Dictionary = describe.call(device)
		brand = PadMap.brand_of(String(info.get("name", "")), int(info.get("vendor", 0)))
	return _tell(was)


func _to_keys() -> bool:
	_way = 0.0
	if not pad or forced != &"":
		return false
	pad = false
	changed.emit()
	return true


func _tell(was: Array) -> bool:
	if was == [pad, brand]:
		return false
	changed.emit()
	return true


static func _describe(device: int) -> Dictionary:
	return {"name": Input.get_joy_name(device), "vendor": int(str(Input.get_joy_info(device).get("vendor_id", 0)))}
