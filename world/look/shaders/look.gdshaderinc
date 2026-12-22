// Steckplatz für den Look. Diese Fassung ist „Classic“: Die Makros sind leer, die Shader übersetzen
// genau so, als stünden sie nicht da. Für einen anderen Look legt LookMaterials eine zweite Fassung
// des Shaders an, die statt dieser Datei dessen Licht einbindet (comic, clay, gouache .gdshaderinc).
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
