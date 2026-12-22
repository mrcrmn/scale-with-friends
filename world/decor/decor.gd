class_name Decor
extends Node3D
## Hängt alle Deko-Gruppen in die Welt: Innenräume an ihren Raum, alles draußen hierher.
## Nur Optik mit einfacher Kollision, auf Host und Gast gleich, nichts wird übertragen.

var spots: DecorSpots
var _rooms := {}


func _init(free_spots: DecorSpots, garage: Node3D, hall: Node3D) -> void:
	name = "Deko"
	spots = free_spots
	_rooms = {garage: GarageDecor, hall: HallDecor}


func _ready() -> void:
	for room: Node3D in _rooms:
		room.add_child(_rooms[room].new())
	(_rooms.find_key(HallDecor) as Node3D).add_child(TechDecor.new(spots))
	# Reihenfolge = Vorrang bei der Platzsuche
	for group: GDScript in [ShopsDecor, CityDecor, IndustryDecor, HomesDecor, OutdoorDecor, CoolingDecor, CountryDecor, SubstationDecor,
			YardDecor, BacksDecor, WallsDecor, ParkingDecor]:
		add_child(group.new(spots))
