class_name FxSettings
extends RefCounted
## Stärke der Effekte, Lautstärken, Umsehen, Vollbild und die Ansicht im Van, gespeichert in
## user://fx.cfg. Alles 0 bis 1.
## Startoption --calm: kein Wackeln, keine Blitze, halb so viele Teilchen (nur für diesen Start,
## die gespeicherten Werte bleiben).

const PATH := "user://fx.cfg"
const SECTION := "fx"
const DEFAULTS := {
	&"particles": 1.0,   ## Teilchen, Ringe und schwebende Wörter
	&"shake": 1.0,       ## Kamerawackeln und Blickfeldstöße
	&"flash": 1.0,       ## Lichtblitze, Randleuchten und Tempolinien
	&"lightning": 1.0,   ## Schein der Blitze bei Gewitter (0 = nur Donner)
	&"sway": 1.0,        ## Schwanken und Doppelbilder im Rausch (nur das Bild)
	&"master": 1.0,      ## Gesamtlautstärke
	&"world": 1.0,       ## Geräusche in der Welt
	&"ui": 1.0,          ## Oberfläche und Fanfaren
	&"music": 1.0,       ## Hintergrundmusik
	&"rumble": 0.7,      ## Vibration des Gamepads (0 = aus)
	&"triggers": 1.0,    ## Adaptive Trigger des DualSense (0 = aus)
	&"pad_look": 0.5,    ## Tempo beim Umsehen mit dem Stick, 0.5 = normal
	&"mouse_look": 0.5,  ## dasselbe für die Maus
	&"invert_y": 0.0,    ## 1 = senkrecht umgekehrt umsehen (Maus und Stick)
	&"fullscreen": 0.0,  ## 1 = Vollbild
	&"van_outside": 0.0, ## 1 = im Van gilt die Außenkamera (zuletzt gewählte Ansicht)
}
const CALM := {&"particles": 0.5, &"shake": 0.0, &"flash": 0.0, &"lightning": 0.0, &"sway": 0.12}

static var _shared: FxSettings

var values := DEFAULTS.duplicate()
var calm := false        ## --calm: Werte gelten nur für diesen Start
var reflections := ReflectChoice.DEFAULT   ## Spiegelungen: aus, zweite Kamera oder Raytracing
var quality := RenderQuality.DEFAULT       ## wie viele Bildpunkte die 3D-Ansicht rechnet


## Einstellungen des laufenden Spiels (beim ersten Zugriff geladen).
static func shared() -> FxSettings:
	if _shared == null:
		_shared = FxSettings.new()
		_shared.read()
		if OS.get_cmdline_user_args().has("--calm"):
			_shared.calm = true
			_shared.values.merge(CALM, true)
	return _shared


static func amount(key: StringName) -> float:
	return shared().values[key]


func put(key: StringName, value: float) -> void:
	if DEFAULTS.has(key):
		values[key] = clampf(value, 0.0, 1.0)


func read(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key: StringName in DEFAULTS:
		put(key, float(file.get_value(SECTION, String(key), DEFAULTS[key])))
	reflections = ReflectChoice.parse(str(file.get_value(SECTION, "reflections", "")))
	quality = RenderQuality.parse(str(file.get_value(SECTION, "quality", "")))


func write(path := PATH) -> void:
	if calm:
		return
	var file := ConfigFile.new()
	for key: StringName in values:
		file.set_value(SECTION, String(key), values[key])
	file.set_value(SECTION, "reflections", String(ReflectChoice.IDS[reflections]))
	file.set_value(SECTION, "quality", String(RenderQuality.IDS[quality]))
	file.save(path)


## Fenster oder Vollbild. Headless und beim Bildschirmfoto bleibt alles, wie es ist.
func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or Args.screenshot_path != "":
		return
	var full: bool = values[&"fullscreen"] > 0.5
	if full != is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Lautstärken an die Busse geben.
func apply_volume() -> void:
	Sfx.set_volume(&"Master", values[&"master"])
	Sfx.set_volume(Sfx.BUS_WORLD, values[&"world"])
	Sfx.set_volume(Sfx.BUS_UI, values[&"ui"])
	Music.set_volume(values[&"music"])
