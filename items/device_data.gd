class_name DeviceData
extends ItemData
## Geräte für die Garage, die Strom ziehen (Ventilator, Klimaanlage).
## Kühlleistung und Stromaufnahme je Geräteart stehen in Cooling.

## fan oder ac (siehe Cooling)
@export var device_kind: StringName
