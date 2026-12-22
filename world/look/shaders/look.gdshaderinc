// Steckplatz für den Look (LookSwitch). Diese Fassung ist „Classic“: Die drei Makros sind leer, die
// Shader übersetzen genau so, als stünden sie nicht da. Beim Umschalten legt LookSwitch zur Laufzeit
// den Text eines anderen Looks (comic, clay, gouache .gdshaderinc) in diese Datei; Godot übersetzt
// dann alle Shader neu, die sie einbinden.
//
// In jeden beleuchteten Shader gehören deshalb vier Zeilen:
//   #include "res://world/look/shaders/look.gdshaderinc"   oben
//   LOOK_VERTEX(VERTEX)                      am Anfang von vertex() (Gelände: LOOK_VERTEX_WORLD am Ende)
//   LOOK_FRAGMENT(LOOK_SOLID)                am Ende von fragment(), Art der Oberfläche
//   LOOK_LIGHT                               ganz unten
// Arten: LOOK_SOLID, LOOK_LEAF (Laub, ohne Linien), LOOK_GROUND, LOOK_SKIN, LOOK_WATER, LOOK_GLASS,
// LOOK_CALM (Schrift und Bildschirme: bleibt lesbar).
#define LOOK_VERTEX(p)
#define LOOK_VERTEX_WORLD(p, n)
#define LOOK_FRAGMENT(kind)
#define LOOK_LIGHT
