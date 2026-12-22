class_name WeatherData
extends Resource
## Eine Wetterlage (klar, Regen, Gewitter …). Die Simulation (Weather) liest nur das daraus
## gebaute Dictionary (SimConfig.weather_dict); alle Zahlen einer Lage stehen hier.

@export var id: StringName
@export var display_name := ""
## Icon aus assets/ui/icons (ohne .svg) für die Vorhersage
@export var icon := "weather-sun"
## Augenzwinkernde Sätze für die Vorhersage, je Tag einer
@export var quips: PackedStringArray = []

@export_group("Himmel")
## Anteil der Quellwolken 0–1
@export_range(0.0, 1.0) var clouds := 0.45
## Geschlossene Wolkendecke 0–1: nimmt dem Himmel die Farbe und der Sonne die Schatten
@export_range(0.0, 1.0) var veil := 0.0
## Dunst 0–1, bei 1 dichter Nebel
@export_range(0.0, 1.0) var haze := 0.0
## Hitze 0–1: gelbliches, flirrendes Licht
@export_range(0.0, 1.0) var warm := 0.0
## Wie viel Sonne am Boden ankommt 0–1 (auch für Solarfelder)
@export_range(0.0, 1.0) var sun := 1.0

@export_group("Wirkung")
## Windstärke 0–1 (auch für Windräder)
@export_range(0.0, 1.0) var wind := 0.2
@export_range(0.0, 1.0) var rain := 0.0
## Gewitter 0–1: wie oft es blitzt
@export_range(0.0, 1.0) var storm := 0.0
## Grad, die zur Außentemperatur dazukommen
@export var temp := 0.0
## So viele Spielstunden dauert der Wechsel in diese Lage
@export var fade_h := 1.2
