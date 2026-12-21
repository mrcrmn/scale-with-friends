class_name PlayerProfile
extends RefCounted
## Was sich das Spiel über den Spieler merkt (Name, Farbe, Hut), für den nächsten Start.

const SECTION := "player"

static var path := "user://profile.cfg"


## Gespeichertes Profil oder null, wenn es noch keins gibt. Werte über value() lesen.
static func open() -> ConfigFile:
	var cfg := ConfigFile.new()
	return cfg if cfg.load(path) == OK else null


static func value(cfg: ConfigFile, key: String, fallback: Variant) -> Variant:
	return cfg.get_value(SECTION, key, fallback)


## Schreibt die angegebenen Werte; alle anderen bleiben, wie sie sind.
static func save(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	for key: String in values:
		cfg.set_value(SECTION, key, values[key])
	cfg.save(path)
