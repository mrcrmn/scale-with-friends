class_name PlantData
extends Resource
## Werte des stillgelegten Kernkraftwerks: Preis, Bauzeit, Leistung, Betrieb (data/sources/plant.tres).

@export var display_name := "Old Nuclear Plant"
## Kaufpreis der Ruine und Kosten der Restaurierung (€)
@export var price := 1200000.0
@export var restore_cost := 4800000.0
## Bauzeit in Spielstunden
@export var build_h := 72.0
## Leistung im Betrieb (kW)
@export var capacity_kw := 10000.0
## Brennstoff, Personal und Wartung in € je Spielstunde, ohne ECON_SCALE
@export var cost_h := 40.0
## Pause nach einer Notabschaltung, bis der Reaktor wieder angefahren werden darf (Spielstunden)
@export var trip_pause_h := 1.0
## Dieser Standort muss gemietet sein, bevor das Werk verkauft wird
@export var unlock_site: StringName = &"datacenter"
## Einmalige Prämie der Stadt beim ersten Netzanschluss (€)
@export var first_grant := 750000.0
