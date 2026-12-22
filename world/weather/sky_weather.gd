class_name SkyWeather
extends RefCounted
## Himmel, Licht und Dunst nach dem Wetter. DayNight rechnet weiter den heiteren Tag; danach ruft es
## apply() und bekommt ihn bewölkt, verregnet, neblig oder flirrend heiß zurück. Alle Zahlen für das Bild
## der Wetterlagen stehen hier, die Lagen selbst in data/weather/.

## Decke des Himmels: Bedeckung der Haufenwolken nach clouds (Weather)
const COVER := Vector2(0.2, 1.0)
## Sonnenlicht: bei sun = 0 bleibt dieser Anteil
const SUN_LEFT := 0.1
const SUN_VEILED := 0.5                     ## durch eine geschlossene Decke kommt kaum noch gerichtetes Licht
const DISK := 30.0                          ## Helligkeit der Sonnenscheibe (Vorgabe von Sky3D)
const SUN_TINT := Color(1.0, 0.965, 0.9)    ## wie in DayNight._style
const SUN_VEIL := Color(0.84, 0.92, 1.0)    ## durch die Wolkendecke kühler, sonst wird sie beige
const SUN_WARM := Color(1.0, 0.9, 0.7)
## Grundlicht aus dem Himmel wird unter Wolken kräftiger, weil die Schatten verschwinden
const AMBIENT_VEIL := 1.9
const AMBIENT_VEIL_NIGHT := 0.8
## Belichtung: unter einer Wolkendecke etwas dunkler, sonst sähe Regen wie ein heller Tag aus
const EXPOSURE_VEIL := 0.94
const NOON_VEIL := 1.18
## Gewitter drückt den Himmel und das Grundlicht so weit herunter (Tag)
const STORM_SKY := 0.62
const STORM_AMBIENT := 0.74
const GROUND := Color(0.55, 0.62, 0.5)      ## wie in DayNight._style
const GROUND_VEIL := Color(0.66, 0.7, 0.71) ## heller nicht: Er zählt auch zum Grundlicht und bleicht alles aus
const DAY_TINT := Color(0.88, 0.93, 1.0)    ## wie in DayNight._style
## Farbe des verhangenen Himmels: blaugrau, nie schwarz
const VEIL_TINT := Color(0.8, 0.87, 0.95)
const HORIZON_VEIL := Color(0.78, 0.8, 0.86)
const DUSK_VEIL := Color(0.74, 0.7, 0.76)   ## Abendrot hinter Wolken
## Wellenlängen, nach denen die Luft streut: verhangen fast alle gleich, dann ist der Himmel grau statt blau
const AIR := Vector3(680.0, 550.0, 440.0)
const AIR_VEIL := Vector3(585.0, 550.0, 520.0)
const SATURATION := Vector2(1.12, 0.98)
## Dunst: Beginn und Ende des Tiefennebels (m) heiter, im Regen (haze 0,4) und im Nebel (haze 1)
const HAZE_BEGIN := Vector3(180.0, 30.0, 2.0)
const HAZE_END := Vector3(2000.0, 700.0, 90.0)
## Von drinnen gesehen beginnt er erst vor der Tür (m)
const HAZE_ROOM := 14.0
const HAZE_LOW := 0.55
const HAZE_COLOR := Color(0.78, 0.86, 0.96)
const HAZE_GREY := Color(0.72, 0.77, 0.83)
const HAZE_FOG := Color(0.83, 0.86, 0.88)
const HAZE_WARM := Color(1.0, 0.88, 0.68)
const HAZE_DARK := Color(0.5, 0.72, 1.12)     ## nachts bläulich wie das Mondlicht, neutrales Grau wirkte braun

var now := {}          ## Weather.at() für dieses Bild; leer = heiterer Tag wie ohne Wetter
var night := 0.0       ## 0 am Tag bis 1 in der Nacht, wie zuletzt übergeben
var indoors := 0.0     ## Kamera unter einem Dach 0–1


func apply(sky: Sky3D, dark: float, noon: float) -> void:
	night = dark
	if now.is_empty() or sky.sky == null:
		return
	var dome: SkyDome = sky.sky
	var env := sky.environment
	var veil: float = now.veil
	var warm: float = now.warm
	var day := 1.0 - night
	var gloom := lerpf(1.0, STORM_SKY, float(now.storm) * day)

	dome.cumulus_coverage = lerpf(COVER.x, COVER.y, now.clouds)
	dome.cumulus_absorption = lerpf(2.0, 3.2, veil)
	dome.cumulus_thickness = lerpf(0.0243, 0.034, veil)
	dome.cirrus_coverage = lerpf(0.4, 0.8, veil)
	sky.cloud_intensity = lerpf(0.7, 0.6, veil) * gloom
	sky.wind_speed = lerpf(0.6, 9.0, now.wind)
	dome.atm_day_tint = DAY_TINT.lerp(VEIL_TINT, veil)
	dome.atm_sun_intensity = lerpf(18.0, 15.0, veil) * gloom
	dome.atm_wavelengths = AIR.lerp(AIR_VEIL, veil)
	# DayNight setzt die Farben am Horizont nur, wenn sich der Sonnenstand ändert: deshalb von dort ausgehen
	dome.atm_horizon_light_tint = DayNight.HORIZON.lerp(DayNight.HORIZON_NIGHT, night).lerp(HORIZON_VEIL, veil * day)
	dome.ground_color = GROUND.lerp(GROUND_VEIL, veil)     # sonst liegt unter dem Horizont ein dunkler Strich
	dome.sun_horizon_light_color = DayNight.DUSK.lerp(DayNight.NIGHT, night).lerp(DUSK_VEIL, veil * day * 0.75)
	dome.sun_light_color = SUN_TINT.lerp(SUN_WARM, warm).lerp(SUN_VEIL, veil)

	sky.sun_energy = DayNight.SUN * lerpf(SUN_LEFT, 1.0, now.sun) * lerpf(1.0, SUN_VEILED, veil) * lerpf(1.0, 1.12, warm)
	sky.sun.light_specular = 1.0 - veil                    # kein Sonnenstreif auf nasser Straße unter Wolken
	dome.sun_disk_intensity = lerpf(DISK, 0.0, smoothstep(0.2, 0.8, maxf(veil, now.haze)))
	dome.atm_sun_mie_intensity = lerpf(1.0, 0.15, maxf(veil, now.haze * 0.6))
	sky.moon_energy = DayNight.MOON * lerpf(0.35, 1.0, now.sun)
	sky.ambient_energy *= lerpf(1.0, lerpf(AMBIENT_VEIL, AMBIENT_VEIL_NIGHT, night), veil) * lerpf(1.0, STORM_AMBIENT, float(now.storm) * day)
	sky.tonemap_exposure *= lerpf(1.0, EXPOSURE_VEIL * lerpf(1.0, NOON_VEIL, noon), veil)
	if env == null:
		return
	env.adjustment_saturation = lerpf(SATURATION.x, SATURATION.y, veil * day)
	var haze: float = now.haze
	env.fog_depth_begin = maxf(_three(HAZE_BEGIN, haze), HAZE_ROOM * indoors)
	env.fog_depth_end = _three(HAZE_END, haze)
	env.fog_depth_curve = lerpf(1.1, 0.6, haze)
	env.fog_light_color = HAZE_COLOR.lerp(HAZE_GREY, maxf(veil, haze)).lerp(HAZE_FOG, smoothstep(0.5, 1.0, haze)).lerp(HAZE_WARM, warm * day) * Color.WHITE.lerp(HAZE_DARK, night * maxf(veil, haze))
	env.fog_aerial_perspective = lerpf(lerpf(0.75, 0.25, haze), 0.3, warm)
	env.fog_sky_affect = lerpf(haze * 0.5, 0.97, smoothstep(0.5, 1.0, haze))
	env.fog_light_energy *= lerpf(1.0, lerpf(0.8, 0.8, night), maxf(veil, haze)) * lerpf(1.0, 0.8, float(now.storm) * day)
	# Bei tiefer Sonne leuchtet der Dunst nicht mehr heller als der Himmel dahinter
	var low := (1.0 - smoothstep(0.0, 0.4, sky.sun.global_basis.z.normalized().y)) * day
	env.fog_light_energy *= lerpf(1.0, HAZE_LOW, low * maxf(veil, haze))


## Zwischenwert auf drei Stützen: 0, 0,4 und 1.
static func _three(v: Vector3, x: float) -> float:
	return lerpf(v.x, v.y, x / 0.4) if x < 0.4 else lerpf(v.y, v.z, (x - 0.4) / 0.6)
