class_name SiteData
extends Resource
## Ein Standort: die Garage (Startbedingungen) oder eine mietbare Halle. SimConfig baut
## daraus die Konfiguration der GameSim.

@export var id: StringName
@export var display_name := ""
## Standortstufe: 1 Garage, 2 Gewerbehalle, 3 Rechenzentrum (schaltet Modellgenerationen frei)
@export var tier := 1
## Startkapital und Dispo-Kredit (Euro)
@export var cash := 12000.0
@export var credit := 8000.0
## Uhrzeit beim Start
@export var start_hour := 9.0
## Stromkreise mit eigener Sicherung, Belastbarkeit je Kreis und Hausanschluss (kW)
@export var circuits := 3
@export var circuit_kw := 3.0
@export var site_kw := 15.0
@export var catalog: Array[CatalogEntry] = []
@export var models: Array[ModelData] = []
@export var candidates: Array[CandidateData] = []
## Racks am Standort (Anzeige; die Szene baut sie)
@export var racks := 1
## Stromschiene für schlüsselfertige Racks (TurnkeyFloor): Zahl der Abgänge und Belastbarkeit je Abgang
@export var feeds := 0
@export var feed_kw := 0.0
## Miete je Geschäftsmonat (= Spieltag) und Kaution beim Einzug; 0 = gehört schon dir
@export var rent_month := 0.0
@export var deposit := 0.0
## Voraussetzung zum Mieten: leer = sofort, &"seed" bzw. &"series_a" = nach dieser Finanzierungsrunde
@export var unlock: StringName
## Dazu nötige Forschung (leer = keine)
@export var unlock_tech: StringName
## Bauzeit in Spielstunden: Der Standort wird erst gebaut, deposit sind dann die Baukosten (0 = steht schon)
@export var build_h := 0.0
## Ausbaustufen des Netzanschlusses als (kW, Kosten in €, Wartezeit in Spielstunden); die erste gehört
## zum Bau und ersetzt site_kw. Leer = fester Hausanschluss
@export var hookup: Array[Vector3] = []
## Fest eingebaute Kühlanlagen, je eine an den ersten Steckkreisen: Zahl, Kühlleistung und Strom je Anlage (kW)
@export var plants := 0
@export var plant_cool_kw := 0.0
@export var plant_power_kw := 0.0
## Raumklima: Wärmeleitwert der Wände, Zusatz bei offenem Tor (kW/K), Wärmekapazität (kWh/K)
@export var k_walls := 0.08
@export var k_door := 0.35
@export var heat_capacity := 0.35
## USV oder Generator: ein Netzausfall lässt die Hauptsicherung hier nicht fallen
@export var backup_power := false
## Nachbarschaft: wie empfindlich sie auf Lärm und Strom reagiert (Fußabdruck) und was ein Straßenfest kostet
@export var neighbor_sensitivity := 1.0
@export var party_cost := 1500.0
