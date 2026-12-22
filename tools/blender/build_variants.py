"""Varianten vorhandener Teile für Natur und Straße, damit in der Welt nichts gestempelt wirkt.

Schreibt assets/models/variants.glb; world/kit.gd lädt sie nach nature.glb und street.glb. Aufbau wie dort: ein
gepacktes Material je Teil, „tint“ nimmt die Farbe der Instanz, dazu Schattierung als Eckenfarbe.

Eine neue Variante braucht hier ein Modell und in data/variants/<familie>.tres einen Eintrag (VariantForm);
Auswahl, Nachbarn und Farben macht dann world/variants/variants.gd. Varianten für Industrie, Hafen und Gärten
stehen in build_variants_props.py.

blender -b --factory-startup -P tools/blender/build_variants.py [-- --preview <ordner> [--only <gruppe,gruppe>]]
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib  # noqa: E402
import variants_nature as plants  # noqa: E402
import variants_street as street  # noqa: E402

## Gruppe -> (Baufunktionen, Abstand in der Vorschau)
GROUPS = {
    "baeume": (plants.TREES[:5], 4.0), "baeume2": (plants.TREES[5:10], 4.0), "birken": (plants.TREES[10:], 3.0), "nadel": (plants.PINES, 3.4),
    "buesche": (plants.BUSHES, 2.3), "steine": (plants.ROCKS, 2.6), "kakteen": (plants.CACTI, 2.3), "ufer": (plants.SHORE, 2.0),
    "klein": (plants.SMALL, 0.7),
}
GROUPS.update(street.GROUPS)


def main():
    stage = lib.Stage("SWF_Variants", "variants.glb", "Variants")
    names = {}
    for row, (group, (builders, gap)) in enumerate(GROUPS.items()):
        before = set(lib.PARTS)
        for i, fn in enumerate(builders):
            fn((i * gap, row * 6.0))
        names[group] = [n for n in lib.PARTS if n not in before]
    lib.pack_materials()
    lib.tint_material()
    result = stage.finish()
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(names)
        lib.unpack_materials()
        lib.closeups(stage, folder, {g: names[g] for g in only}, (-0.25, 0.28, 0.9))
    print(result)


if __name__ == "__main__":
    main()
