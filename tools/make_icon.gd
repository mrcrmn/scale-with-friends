extends SceneTree
## Schreibt das Windows-Icon assets/icon/icon.ico aus assets/icon/icon.svg.
## Jede Größe wird direkt aus dem SVG gerendert (scharf auch bei 16 px) und als PNG ins ICO gelegt.
## Aufruf: $GODOT --headless --path . -s tools/make_icon.gd
## Nach Änderungen am SVG erneut laufen lassen und icon.ico einchecken.

const SRC := "res://assets/icon/icon.svg"
const OUT := "res://assets/icon/icon.ico"
const SIZES := [16, 20, 24, 32, 40, 48, 64, 128, 256]
const SVG_SIZE := 1024.0


func _initialize() -> void:
	var svg := FileAccess.get_file_as_bytes(SRC)
	if svg.is_empty():
		push_error("Icon fehlt: " + SRC)
		quit(1)
		return
	var pngs: Array[PackedByteArray] = []
	for s: int in SIZES:
		var img := Image.new()
		var err := img.load_svg_from_buffer(svg, s / SVG_SIZE)
		if err != OK or img.get_width() != s:
			push_error("SVG ließ sich nicht in %d px rendern" % s)
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)
		pngs.append(img.save_png_to_buffer())
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	# ICONDIR: reserviert, Typ 1 = Icon, Anzahl
	f.store_16(0)
	f.store_16(1)
	f.store_16(SIZES.size())
	var offset := 6 + 16 * SIZES.size()
	for i in SIZES.size():
		var s: int = SIZES[i]
		f.store_8(0 if s >= 256 else s)   # Breite (0 = 256)
		f.store_8(0 if s >= 256 else s)   # Höhe
		f.store_8(0)                      # Farben in der Palette
		f.store_8(0)
		f.store_16(1)                     # Farbebenen
		f.store_16(32)                    # Bit je Pixel
		f.store_32(pngs[i].size())
		f.store_32(offset)
		offset += pngs[i].size()
	for p in pngs:
		f.store_buffer(p)
	f.close()
	print("ICON %s: %d Größen, %d Bytes" % [OUT, SIZES.size(), offset])
	quit()
