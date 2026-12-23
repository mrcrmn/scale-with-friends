class_name RenewablesData
extends Resource
## Preise und Leistung von Solarfeld, Windrädern und Batterien (Werte in data/power/renewables.tres).
## Ein Spieltag zählt beim Geld als Monat: lease_month ist also die Pacht je Spieltag.

const FILE := "res://data/power/renewables.tres"

@export_group("Solarfeld")
@export var field_price := 180000.0        ## Grundstück samt der alten Reihen, die noch laufen
@export var old_rows := 2
@export var rows := 12                     ## so viele Reihen passen auf das Feld (RenewablesPlan)
@export var tables := 18                   ## Tische je Reihe
@export var row_price := 60000.0
@export var row_kw := 150.0                ## Spitzenleistung einer Reihe
@export var row_hours := 4.0               ## Bauzeit je Reihe (Spielstunden)
@export var dust_hours := 96.0             ## so lange, bis ein geputzter Tisch wieder ganz staubig ist
@export_range(0.0, 1.0) var dust_loss := 0.35   ## so viel schluckt eine volle Staubschicht
@export var rain_wash_h := 1.2             ## so lange braucht Starkregen, um alles abzuwaschen

@export_group("Windräder")
@export var turbines := 5
@export var turbine_kw := 600.0
@export var lease_deposit := 25000.0
@export var lease_month := 9000.0
@export_range(0.0, 1.0) var wind_from := 0.08   ## darunter dreht sich nichts …
@export_range(0.0, 1.0) var wind_full := 0.7    ## … und ab hier läuft das Rad mit voller Leistung
@export_range(0.0, 1.0) var stuck_chance := 0.5 ## nach einem Sturm klemmt so oft die Bremse eines Rades

@export_group("Batterien")
@export var units := 4                     ## Fundamente für Container am Solarfeld …
@export var dc_units := 4                  ## … und am Rechenzentrum
@export var unit_price := 90000.0
@export var unit_kwh := 2000.0
@export var unit_kw := 500.0
@export var unit_hours := 6.0              ## Lieferzeit je Container (Spielstunden)
@export_range(0.0, 1.0) var efficiency := 0.9   ## Anteil, der vom Laden übrig bleibt


static func current() -> RenewablesData:
	return load(FILE) as RenewablesData
