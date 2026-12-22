class_name DeviceData
extends ItemData
## Geräte, die Strom ziehen und kühlen (Ventilator, Klimagerät). Jedes bringt seine Werte mit;
## SimConfig.hardware_spec gibt sie an die Simulation weiter (siehe Cooling).

## fan wälzt Luft um, ac schafft Wärme aus dem Raum
@export var device_kind: StringName
## Kühlleistung in kW (nur ac)
@export var cool_kw := 0.0
## Stromaufnahme unter Volllast in kW
@export var power_kw := 0.0
## Luftbewegung in Frostbyte-Ventilatoren (nur fan)
@export var airflow := 0.0
## Lärm für die Nachbarn (siehe Footprint)
@export var noise := 0.0
## Regelt stufenlos auf die Zieltemperatur, statt ganz an- und ganz auszugehen (nur ac)
@export var inverter := false
