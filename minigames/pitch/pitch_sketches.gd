class_name PitchSketches
## Was der Bot malen kann: zu einem Dutzend Begriffen eine Skizze aus Strichen, in der Reihenfolge, in
## der man sie auch von Hand malen würde (erst die Form, dann der Witz). Ohne Buchstaben und Zahlen,
## die sind auch für die Mitspieler tabu. Maße in Rasterpunkten.

const K := BoardScript.BLACK
const B := BoardScript.BLUE
const R := BoardScript.RED
const G := BoardScript.GREEN
const MID := Vector2(1600, 1000)


static func words() -> PackedStringArray:
	return PackedStringArray(["Robot", "Pie chart", "Cloud", "Rocket launch", "Hourglass", "Server rack", "Firewall",
		"Sinking ship", "Trophy", "Hockey stick curve", "Rubber duck", "Alarm clock", "Tip of the iceberg"])


## Skizze zu diesem Begriff, null = kann er nicht.
static func of(word: String) -> BoardLog:
	var at := words().find(word)
	if at < 0:
		return null
	var s := BoardScript.new(20 + at)
	[_robot, _pie, _cloud, _rocket, _hourglass, _rack, _firewall, _ship, _trophy, _hockey, _duck, _alarm, _iceberg][at].call(s)
	return s.log


## Linienzug um einen Punkt; x, y abwechselnd.
static func _go(s: BoardScript, o: Vector2, xy: Array, tool: int, soft := false) -> void:
	var line := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		line.append(o + Vector2(xy[i], xy[i + 1]))
	s.stroke(BoardScript.curve(line, 6) if soft else line, tool)


static func _robot(s: BoardScript) -> void:
	var o := MID
	_go(s, o, [-260, -500, 260, -505, 265, -130, -262, -125, -260, -505], B)
	s.circle(o + Vector2(-120, -330), 58, B)
	s.circle(o + Vector2(125, -330), 58, B)
	_go(s, o, [-130, -210, -60, -225, 0, -205, 70, -225, 140, -210], R)
	_go(s, o, [0, -505, 5, -610], B)
	s.circle(o + Vector2(5, -650), 38, R)
	_go(s, o, [-340, -60, 340, -62, 335, 420, -338, 422, -340, -65], B)
	_go(s, o, [-342, 20, -520, 120, -540, 330], B)
	_go(s, o, [-600, 330, -590, 420, -540, 335, -480, 415, -475, 325], B)
	_go(s, o, [342, 20, 530, -90, 560, -290], B)
	_go(s, o, [500, -290, 505, -385, 562, -300, 615, -385, 620, -290], B)
	_go(s, o, [-180, 424, -185, 680, -290, 690], B)
	_go(s, o, [180, 424, 185, 680, 290, 690], B)
	s.circle(o + Vector2(-190, 90), 40, R)
	s.circle(o + Vector2(-60, 90), 40, G)
	_go(s, o, [-230, 260, -130, 200, -20, 310, 90, 170, 230, 250], G)


static func _pie(s: BoardScript) -> void:
	var o := MID + Vector2(-40, 20)
	s.circle(o, 620, K)
	_go(s, o, [0, 0, 20, -615], K)
	_go(s, o, [0, 0, 590, -190], K)
	_go(s, o, [0, 0, 420, 455], K)
	_go(s, o, [70, -540, 90, -90, 180, -530, 190, -130, 290, -480, 290, -160, 390, -420, 400, -180, 490, -300, 480, -190], R)
	_go(s, o, [120, 0, 560, -110, 200, 60, 600, 10, 270, 160, 570, 130, 330, 260, 510, 280], G)
	s.arrow(o + Vector2(1050, -560), o + Vector2(560, -420), K, 80)
	_go(s, o, [1100, -640, 1180, -700, 1260, -640, 1230, -560, 1180, -540, 1180, -470], R, true)
	_go(s, o, [1180, -400, 1186, -392], R)


static func _cloud(s: BoardScript) -> void:
	_go(s, MID, [-560, 180, -720, 100, -700, -110, -520, -150, -470, -360, -230, -430, -60, -310, 120, -440, 350, -340,
		380, -160, 590, -130, 640, 80, 500, 190, 0, 200, -560, 180], B, true)
	_go(s, MID, [-330, -200, -270, -280, -170, -300], B, true)
	for i in 3:
		_go(s, MID, [-380 + 350 * i, 300, -430 + 350 * i, 480], B)
		_go(s, MID, [-230 + 350 * i, 420, -280 + 350 * i, 600], B)
	_go(s, MID, [-250, -60, -180, -60], K)
	_go(s, MID, [90, -60, 160, -60], K)
	_go(s, MID, [-120, 40, -40, 80, 40, 40], K, true)


static func _rocket(s: BoardScript) -> void:
	var o := MID + Vector2(0, -120)
	_go(s, o, [-190, 380, -230, 60, -170, -330, 0, -640, 170, -330, 230, 60, 190, 380], K, true)
	_go(s, o, [-190, 380, 190, 382], K)
	_go(s, o, [-178, -300, 0, -270, 178, -300], K, true)
	s.circle(o + Vector2(0, -90), 100, B)
	_go(s, o, [-222, 130, -400, 330, -390, 480, -195, 370], R)
	_go(s, o, [222, 130, 400, 330, 390, 480, 195, 370], R)
	_go(s, o, [-130, 400, -190, 640, -90, 560, -40, 800, 20, 580, 110, 760, 120, 560, 190, 640, 130, 400], R)
	_go(s, o, [-60, 420, -30, 600, 40, 480, 60, 420], R)
	for side: float in [-1.0, 1.0]:
		s.circle(o + Vector2(330 * side, 860), 130, K, 0.75)
		s.circle(o + Vector2(560 * side, 890), 100, K, 0.75)
	_go(s, o, [-700, -400, -700, -300], B)
	_go(s, o, [-750, -350, -650, -350], B)
	_go(s, o, [690, -150, 690, -50], B)
	_go(s, o, [640, -100, 740, -100], B)


static func _hourglass(s: BoardScript) -> void:
	_go(s, MID, [-420, -680, 420, -684], K)
	_go(s, MID, [-420, 680, 420, 684], K)
	_go(s, MID, [-340, -680, -330, -380, -40, 0, -330, 380, -340, 680], K)
	_go(s, MID, [340, -680, 330, -380, 40, 0, 330, 380, 340, 680], K)
	_go(s, MID, [-290, -330, 285, -335], R)
	_go(s, MID, [-250, -300, 230, -290, -190, -240, 170, -210, -120, -160, 100, -130, -60, -90, 40, -60], R)
	_go(s, MID, [0, -30, 4, 430], R)
	_go(s, MID, [-290, 640, -120, 500, 10, 430, 130, 500, 290, 640], R, true)
	_go(s, MID, [-200, 610, 190, 600, -120, 550, 110, 530], R)


static func _rack(s: BoardScript) -> void:
	_go(s, MID, [-420, -760, 420, -764, 424, 740, -422, 744, -420, -764], K)
	_go(s, MID, [-340, 744, -340, 820], K)
	_go(s, MID, [340, 744, 340, 820], K)
	for i in 5:
		var y := -690.0 + 280.0 * i
		_go(s, MID, [-350, y, 350, y - 3, 352, y + 220, -350, y + 222, -350, y], B)
		s.circle(MID + Vector2(-270, y + 110), 28, R if i == 2 else G)
		_go(s, MID, [-150, y + 80, 290, y + 78], B)
		_go(s, MID, [-150, y + 145, 290, y + 143], B)
	_go(s, MID, [470, -120, 560, -200, 500, -300, 610, -400], R, true)
	_go(s, MID, [560, -60, 650, -150, 600, -240, 700, -340], R, true)


static func _firewall(s: BoardScript) -> void:
	for i in 5:
		_go(s, MID, [-760, 620 - 170 * i, 760, 616 - 170 * i], K)
	for i in 4:
		for k in 5:
			var x := -760.0 + 340.0 * k + (170.0 if i % 2 == 1 else 0.0)
			if x < 761.0:
				_go(s, MID, [x, 616 - 170 * i, x + 4, 450 - 170 * i], K)
	_go(s, MID, [-700, -70, -740, -300, -600, -200, -560, -520, -420, -250, -330, -430, -270, -180, -120, -640, 0, -260,
		90, -460, 180, -220, 330, -600, 420, -240, 540, -420, 600, -200, 730, -330, 700, -70], R, true)
	_go(s, MID, [-480, -80, -430, -240, -340, -80], R, true)
	_go(s, MID, [-60, -80, -10, -290, 80, -80], R, true)
	_go(s, MID, [380, -80, 440, -230, 520, -80], R, true)


static func _ship(s: BoardScript) -> void:
	var o := MID + Vector2(0, 100)
	_go(s, o, [-620, 160, -400, -330, 560, 60, 330, 330], K)
	_go(s, o, [-250, -270, -120, -560, 130, -455, 40, -150], K)
	_go(s, o, [-60, -535, 20, -720, 130, -675, 60, -485], R)
	s.circle(o + Vector2(-290, -80), 48, K)
	s.circle(o + Vector2(-90, 0), 48, K)
	s.circle(o + Vector2(110, 80), 48, K)
	for i in 3:
		var y := 260.0 + 170.0 * i
		_go(s, o, [-1000, y, -800, y - 90, -600, y, -400, y - 90, -200, y, 0, y - 90, 200, y, 400, y - 90, 600, y, 800, y - 90, 1000, y], B, true)
	_go(s, o, [640, -480, 700, -600, 800, -480, 900, -600, 960, -480], R)
	s.circle(o + Vector2(800, -640), 60, R)


static func _trophy(s: BoardScript) -> void:
	_go(s, MID, [-360, -640, 360, -644], K)
	_go(s, MID, [-350, -640, -320, -220, -120, 60, 0, 80, 120, 60, 320, -220, 350, -640], K, true)
	_go(s, MID, [-345, -520, -580, -540, -560, -220, -290, -150], K, true)
	_go(s, MID, [345, -520, 580, -540, 560, -220, 290, -150], K, true)
	_go(s, MID, [-50, 84, -60, 330], K)
	_go(s, MID, [50, 84, 60, 330], K)
	_go(s, MID, [-280, 330, 280, 328, 300, 560, -300, 562, -280, 330], K)
	_go(s, MID, [0, -510, 50, -370, 190, -365, 80, -275, 125, -130, 0, -215, -125, -130, -80, -275, -190, -365, -50, -370, 0, -510], R)
	for i in 5:
		var ray := Vector2.from_angle(-PI * (0.15 + 0.175 * i))
		_go(s, MID + Vector2(0, -330), [ray.x * 760, ray.y * 460, ray.x * 900, ray.y * 545], G)


static func _hockey(s: BoardScript) -> void:
	s.arrow(MID + Vector2(-900, 640), MID + Vector2(-900, -680), K, 90)
	s.arrow(MID + Vector2(-900, 640), MID + Vector2(960, 640), K, 90)
	_go(s, MID, [-840, 540, -300, 520, 60, 470, 260, 330, 420, 0, 560, -380, 660, -700], R, true)
	_go(s, MID, [540, -600, 662, -710, 730, -560], R)
	s.circle(MID + Vector2(-1090, -540), 90, G)
	s.circle(MID + Vector2(-1090, -540), 52, G)
	s.circle(MID + Vector2(-420, 590), 60, K, 0.4)
	_go(s, MID, [-760, -300, -640, -420, -480, -300, -340, -440], G, true)


static func _duck(s: BoardScript) -> void:
	_go(s, MID, [-330, -160, -420, -330, -330, -540, -110, -590, 70, -480, 90, -280, 30, -130, 200, -60, 480, -90, 720, -260,
		700, 100, 520, 370, 100, 450, -330, 400, -520, 190, -480, -30, -330, -160], K, true)
	_go(s, MID, [-405, -390, -640, -360, -650, -290, -410, -270], R)
	_go(s, MID, [-640, -325, -420, -330], R)
	s.circle(MID + Vector2(-180, -400), 45, K)
	_go(s, MID, [0, 40, 240, 0, 430, 60, 330, 220, 100, 240, 0, 40], K, true)
	_go(s, MID, [-900, 460, -720, 390, -540, 470, -340, 400, -140, 480, 80, 400, 300, 480, 520, 400, 740, 470, 920, 400], B, true)
	s.circle(MID + Vector2(-760, -100), 70, B)
	s.circle(MID + Vector2(-880, -300), 45, B)


static func _alarm(s: BoardScript) -> void:
	s.circle(MID, 520, K)
	_go(s, MID, [0, 0, -10, -350], K)
	_go(s, MID, [0, 0, 250, 90], K)
	for i in 12:
		var ray := Vector2.from_angle(TAU * i / 12.0)
		_go(s, MID, [ray.x * 440, ray.y * 440, ray.x * 490, ray.y * 490], K)
	for side: float in [-1.0, 1.0]:
		_go(s, MID, [470 * side, -330, 590 * side, -520, 430 * side, -640, 270 * side, -490], R, true)
		_go(s, MID, [330 * side, 420, 440 * side, 620], K)
		_go(s, MID, [690 * side, -640, 780 * side, -540, 800 * side, -400], R, true)
		_go(s, MID, [780 * side, -740, 890 * side, -600, 920 * side, -410], R, true)
	_go(s, MID, [-60, 170, 0, 210, 60, 165], K, true)


static func _iceberg(s: BoardScript) -> void:
	_go(s, MID, [-1100, -200, -900, -260, -700, -200, -500, -260, -300, -200], B, true)
	_go(s, MID, [320, -200, 520, -260, 720, -200, 920, -260, 1100, -200], B, true)
	_go(s, MID, [-280, -210, -190, -480, -60, -420, 40, -640, 170, -430, 300, -210], K)
	_go(s, MID, [-280, -200, -620, 100, -540, 420, -260, 560, -60, 800, 240, 620, 600, 440, 640, 80, 300, -200], B)
	_go(s, MID, [-420, 100, -200, 240, -240, 440], B)
	_go(s, MID, [330, 60, 160, 260, 300, 420], B)
	_go(s, MID, [-900, -420, -640, -420, -690, -330, -860, -330, -900, -420], R)
	_go(s, MID, [-770, -420, -770, -600, -660, -470, -770, -470], R)
