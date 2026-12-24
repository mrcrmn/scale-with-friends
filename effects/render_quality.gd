class_name RenderQuality
extends RefCounted
## Wie viele Bildpunkte die 3D-Ansicht wirklich rechnet (ohne Nodes bis auf apply). Ein Bildschirm mit vielen
## Punkten kostet die Grafikkarte das Doppelte, ohne dass man es sieht: Ein MacBook meldet im Vollbild 3600 × 2338,
## mehr als sein Panel hat. „Balanced“ rechnet deshalb höchstens so viele Punkte wie ein 1440p-Bildschirm mit etwas
## Reserve, den Rest ergänzt MetalFX (Mac) oder FSR. Fenster und kleinere Bildschirme bleiben, wie sie sind;
## Oberfläche und Schrift sind immer voll aufgelöst.

enum Level {FAST, BALANCED, SHARP}
const IDS: Array[StringName] = [&"fast", &"balanced", &"sharp"]
const DEFAULT := Level.BALANCED
const PIXELS: Array[float] = [2.1e6, 4.2e6, INF]       ## Obergrenze je Stufe
const LEAST := 0.5                                     ## weiter kann kein Verfahren sauber hochrechnen
const WORTH := 0.95                                    ## darüber lohnt es nicht: gleich alles rechnen

static var _screen := false      ## schaut gerade jemand auf ein Display, das Bildpunkt für Bildpunkt passt?


static func parse(word: String, fallback := DEFAULT) -> Level:
	var i := IDS.find(StringName(word.strip_edges().to_lower()))
	return i as Level if i >= 0 else fallback


## Anteil der Kantenlänge, der gerechnet wird.
static func share(size: Vector2i, level: Level) -> float:
	var s := sqrt(PIXELS[level] / maxf(float(size.x) * size.y, 1.0))
	return 1.0 if s > WORTH else maxf(s, LEAST)


static func scaler(driver: String) -> Viewport.Scaling3DMode:
	return Viewport.SCALING_3D_MODE_METALFX_SPATIAL if driver == "metal" else Viewport.SCALING_3D_MODE_FSR


## Weiche Schatten in Ecken und unter Möbeln
static func corners(level: Level) -> bool:
	return level != Level.FAST


static func wanted() -> Level:
	return parse(Args.quality, FxSettings.shared().quality)


static func apply(view: Viewport) -> void:
	var level := wanted()
	var part := 1.0 if _screen or DisplayServer.get_name() == "headless" else share(DisplayServer.window_get_size(), level)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if part >= 1.0 else scaler(RenderingServer.get_current_rendering_driver_name())
	view.scaling_3d_scale = part
	view.msaa_3d = Viewport.MSAA_2X if level == Level.FAST else Viewport.MSAA_4X


## Laptop und Navi zeigen ihr Bild Punkt für Punkt über die 3D-Ansicht: Solange jemand davor sitzt, wird alles gerechnet.
static func on_screen(view: Viewport, on: bool) -> void:
	if on != _screen:
		_screen = on
		if view:
			apply(view)
