extends GutTest
## Ansicht im Van: Sie bleibt über das Aussteigen hinweg, und R3 schaut gehalten nach hinten.

var _van: Van
var _blob: Blob
var _was_calm: bool
var _was: float


func before_each() -> void:
	Controls.ensure()
	Van.ensure_input_actions()
	var s := FxSettings.shared()
	_was_calm = s.calm
	_was = s.values[&"van_outside"]
	s.calm = true                     # nichts in die echten Einstellungen schreiben
	s.values[&"van_outside"] = 0.0
	_van = Van.new()
	add_child_autofree(_van)
	_blob = Blob.new()
	_blob.local = true
	add_child_autofree(_blob)


func after_each() -> void:
	_blob.set_vehicle(null, -1)
	FxSettings.shared().values[&"van_outside"] = _was
	FxSettings.shared().calm = _was_calm
	InputDevice.shared().pad = false
	Input.action_release("camera")


func _camera_key() -> void:
	var e := InputEventAction.new()
	e.action = "camera"
	e.pressed = true
	_blob._seated_input(e)


func test_die_gewaehlte_ansicht_bleibt() -> void:
	_blob.set_vehicle(_van, 0)
	assert_false(_blob._outside_cam, "zuerst vom Sitz aus")
	_camera_key()
	assert_true(_blob._outside_cam)
	_blob.set_vehicle(null, -1)
	_blob.set_vehicle(_van, 1)
	assert_true(_blob._outside_cam, "beim nächsten Einsteigen wieder außen, auch als Beifahrer")
	_camera_key()
	_blob.set_vehicle(null, -1)
	_blob.set_vehicle(_van, 0)
	assert_false(_blob._outside_cam)


func test_im_van_wird_nicht_gerannt() -> void:
	_blob.set_vehicle(_van, 0)
	assert_false(PadRig.can_run)
	_blob.set_vehicle(null, -1)
	assert_true(PadRig.can_run)


func test_r3_tippen_und_halten() -> void:
	_blob.set_vehicle(_van, 0)
	_blob.input_enabled = true
	InputDevice.shared().pad = true
	_blob._look_behind(0.1)           # die Taste vom Einsteigen zählt erst nach dem Loslassen
	Input.action_press("camera")
	_blob._look_behind(0.1)
	assert_false(_blob._outside_cam, "erst beim Loslassen")
	Input.action_release("camera")
	_blob._look_behind(0.1)
	assert_true(_blob._outside_cam, "angetippt")
	Input.action_press("camera")
	for i in 5:
		_blob._look_behind(0.1)
	assert_true(_blob._rear, "gehalten: nach hinten")
	Input.action_release("camera")
	_blob._look_behind(0.1)
	assert_false(_blob._rear)
	assert_true(_blob._outside_cam, "die Ansicht bleibt")
