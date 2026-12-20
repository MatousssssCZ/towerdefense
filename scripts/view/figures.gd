extends RefCounted
## Zástupná grafika ve stylu G: jednoduché postavy z oddělených částí
## (tělo, hlava, nohy, zbraň), budovy, dekorace a efekty. Kreslí se kódem,
## dokud v manifestu nejsou finální PNG. Bod (0,0) je vždy pata / kotva.

const OLIVA := Color8(135, 122, 51)
const MODROTISK := Color8(71, 94, 137)
const SMETANA := Color8(253, 228, 168)
const MED := Color8(240, 158, 39)
const KASTAN := Color8(147, 73, 31)
const INKOUST := Color8(48, 37, 30)
const CIHLOVA := Color8(172, 57, 39)
const PISEK := Color8(221, 183, 123)
const OCEL := Color8(150, 150, 140)
const KUZE := Color8(232, 180, 140)
const VLK := Color8(120, 104, 92)
const LIST := Color8(96, 110, 46)

const OUT := 2.0


# ---------------------------------------------------------------- pomůcky

static func blob(ci: CanvasItem, c: Vector2, r: float, fill: Color, line := OUT) -> void:
	ci.draw_circle(c, r + line, INKOUST)
	ci.draw_circle(c, r, fill)


static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, line := OUT) -> void:
	ci.draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, INKOUST, line, true)


static func rect(ci: CanvasItem, r: Rect2, fill: Color, line := OUT) -> void:
	ci.draw_rect(r, fill)
	ci.draw_rect(r, INKOUST, false, line)


static func limb(ci: CanvasItem, a: Vector2, b: Vector2, w: float, fill: Color) -> void:
	ci.draw_line(a, b, INKOUST, w + 2 * OUT)
	ci.draw_circle(a, w * 0.5 + OUT, INKOUST)
	ci.draw_circle(b, w * 0.5 + OUT, INKOUST)
	ci.draw_line(a, b, fill, w)
	ci.draw_circle(a, w * 0.5, fill)
	ci.draw_circle(b, w * 0.5, fill)


static func shadow(ci: CanvasItem, foot: Vector2, w: float, alpha := 0.28) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(foot + Vector2(cos(a) * w, sin(a) * w * 0.32))
	ci.draw_colored_polygon(pts, Color(0.12, 0.09, 0.05, alpha))


## Pózy podle stavu: vrací slovník posunů pro jednotlivé části.
static func pose(state: String, frame: int) -> Dictionary:
	var p := {"bob": 0.0, "leg": 0.0, "arm": 0.0, "lean": 0.0, "weapon": 0.0, "fall": 0.0, "flash": 0.0}
	match state:
		"idle":
			p.bob = [0.0, -0.6, -1.0, -0.6][frame % 4]
			p.arm = [0.0, 0.1, 0.15, 0.1][frame % 4]
		"walk":
			var ph := TAU * (frame % 8) / 8.0
			p.leg = sin(ph)
			p.bob = -absf(sin(ph)) * 2.0
			p.arm = -sin(ph) * 0.5
		"attack":
			# 2 kresby nápřahu, úder na třetí, návrat
			var w := [-0.6, -1.0, 1.0, 0.7, 0.3, 0.0]
			var l := [-0.15, -0.25, 0.3, 0.2, 0.08, 0.0]
			p.weapon = w[clampi(frame, 0, 5)]
			p.lean = l[clampi(frame, 0, 5)]
		"hit":
			p.lean = -0.25
			p.flash = 1.0 if frame == 0 else 0.5
		"fall":
			p.fall = clampf((frame + 1) / 6.0, 0.0, 1.0)
	return p


static func _begin(ci: CanvasItem, foot: Vector2, flip: bool, p: Dictionary, scale := 1.0) -> void:
	var ang: float = -p.fall * PI * 0.5 + p.lean * 0.3
	ci.draw_set_transform(foot + Vector2(0, p.fall * 2.0), ang * (-1.0 if flip else 1.0), Vector2((-1.0 if flip else 1.0) * scale, scale))


static func _end(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _tint(c: Color, p: Dictionary) -> Color:
	return c.lerp(Color.WHITE, 0.55 * p.flash) if p.flash > 0.0 else c


# ---------------------------------------------------------------- jednotky

static func draw_unit(ci: CanvasItem, kind: String, foot: Vector2, state: String, frame: int, flip: bool, flash := 0.0) -> void:
	var p := pose(state, frame)
	p.flash = maxf(p.flash, flash)
	_begin(ci, foot, flip, p)
	match kind:
		"guard":
			_guard(ci, p)
		"bandit":
			_bandit(ci, p)
		"wolf":
			_wolf(ci, p)
		"armored":
			_armored(ci, p)
	_end(ci)


static func _legs(ci: CanvasItem, p: Dictionary, hip: Vector2, len: float, w: float, col: Color, spread := 5.0) -> void:
	var s: float = p.leg * 7.0
	limb(ci, hip + Vector2(-2, 0), Vector2(-spread * 0.4 - s, 0), w, col)
	limb(ci, hip + Vector2(2, 0), Vector2(spread * 0.4 + s, 0), w, col)


static func _guard(ci: CanvasItem, p: Dictionary) -> void:
	var b: float = p.bob
	_legs(ci, p, Vector2(0, -14 + b), 14, 5, _tint(KASTAN, p))
	# tělo – modrá tunika
	poly(ci, PackedVector2Array([Vector2(-9, -15 + b), Vector2(9, -15 + b), Vector2(7, -31 + b), Vector2(-7, -31 + b)]), _tint(MODROTISK, p))
	# zadní ruka s mečem
	var sw := Vector2(10 + p.weapon * 8, -24 + b - p.weapon * 4)
	limb(ci, Vector2(3, -28 + b), sw, 4, _tint(KUZE, p))
	ci.draw_line(sw, sw + Vector2(8 + p.weapon * 6, -12 + p.weapon * 10), INKOUST, 4)
	ci.draw_line(sw, sw + Vector2(8 + p.weapon * 6, -12 + p.weapon * 10), Color8(210, 210, 200), 2)
	# hlava, kulatá přilba o číslo větší, knír
	blob(ci, Vector2(1, -37 + b), 6.5, _tint(KUZE, p))
	ci.draw_line(Vector2(2, -34 + b), Vector2(9, -33 + b), INKOUST, 2.5)
	ci.draw_circle(Vector2(5, -38 + b), 1.2, INKOUST)
	poly(ci, PackedVector2Array([Vector2(-9, -38 + b), Vector2(9, -38 + b), Vector2(7, -45 + b), Vector2(0, -48 + b), Vector2(-7, -45 + b)]), _tint(OCEL, p))
	ci.draw_line(Vector2(-9, -38 + b), Vector2(9, -38 + b), SMETANA, 1.5)
	# kulatý modrý štít s bílým květem (před tělem, při útoku stažený)
	var sh := Vector2(6 - p.weapon * 2, -22 + b)
	blob(ci, sh, 9.0, _tint(MODROTISK, p))
	for i in 5:
		var a := TAU * i / 5.0
		ci.draw_circle(sh + Vector2(cos(a), sin(a)) * 3.5, 2.2, SMETANA)
	ci.draw_circle(sh, 2.0, MED)


static func _bandit(ci: CanvasItem, p: Dictionary) -> void:
	var b: float = p.bob
	_legs(ci, p, Vector2(0, -12 + b), 12, 4.5, _tint(INKOUST.lightened(0.25), p))
	# shrbená záda – trup nakloněný vpřed
	poly(ci, PackedVector2Array([Vector2(-8, -12 + b), Vector2(7, -12 + b), Vector2(9, -27 + b), Vector2(-5, -29 + b)]), _tint(KASTAN.darkened(0.1), p))
	# předsunutá čepel
	var hand := Vector2(12 + p.weapon * 9, -19 + b - p.weapon * 2)
	limb(ci, Vector2(5, -24 + b), hand, 4, _tint(KUZE, p))
	ci.draw_line(hand, hand + Vector2(9 + p.weapon * 4, -2), INKOUST, 4)
	ci.draw_line(hand, hand + Vector2(9 + p.weapon * 4, -2), Color8(215, 215, 205), 2)
	# hlava s vysunutou bradou a špičatou červenou kápí
	blob(ci, Vector2(8, -31 + b), 5.5, _tint(KUZE, p))
	ci.draw_circle(Vector2(11, -32 + b), 1.1, INKOUST)
	poly(ci, PackedVector2Array([Vector2(-4, -26 + b), Vector2(12, -36 + b), Vector2(9, -40 + b), Vector2(-8, -50 + b), Vector2(-3, -36 + b)]), _tint(CIHLOVA, p))


static func _wolf(ci: CanvasItem, p: Dictionary) -> void:
	var b: float = p.bob * 0.6
	var s: float = p.leg * 6.0
	var col := _tint(VLK, p)
	# nízký vlk: čtyři nohy
	limb(ci, Vector2(-12, -10 + b), Vector2(-14 - s, 0), 4, col.darkened(0.15))
	limb(ci, Vector2(10, -10 + b), Vector2(12 + s, 0), 4, col.darkened(0.15))
	limb(ci, Vector2(-9, -10 + b), Vector2(-8 + s, 0), 4, col)
	limb(ci, Vector2(13, -10 + b), Vector2(15 - s, 0), 4, col)
	# tělo a ocas
	poly(ci, PackedVector2Array([Vector2(-18, -12 + b), Vector2(14, -11 + b), Vector2(16, -21 + b), Vector2(-14, -22 + b)]), col)
	ci.draw_line(Vector2(-17, -19 + b), Vector2(-27, -24 + b + p.leg * 2), INKOUST, 6)
	ci.draw_line(Vector2(-17, -19 + b), Vector2(-27, -24 + b + p.leg * 2), col, 3.5)
	# hlava s čenichem, při útoku výpad
	var h := Vector2(20 + p.weapon * 6, -21 + b + p.weapon * 2)
	poly(ci, PackedVector2Array([h + Vector2(-7, 4), h + Vector2(12, 3), h + Vector2(12, -1), h + Vector2(2, -6), h + Vector2(-6, -12), h + Vector2(-8, -3)]), col)
	ci.draw_circle(h + Vector2(3, -2), 1.3, INKOUST)
	ci.draw_circle(h + Vector2(12, 1), 1.6, INKOUST)


static func _armored(ci: CanvasItem, p: Dictionary) -> void:
	var b: float = p.bob * 0.7
	_legs(ci, p, Vector2(0, -15 + b), 15, 7, _tint(OCEL.darkened(0.3), p), 9.0)
	# široký obrněný trup
	poly(ci, PackedVector2Array([Vector2(-15, -14 + b), Vector2(15, -14 + b), Vector2(13, -36 + b), Vector2(-13, -36 + b)]), _tint(OCEL, p))
	ci.draw_line(Vector2(-14, -25 + b), Vector2(14, -25 + b), INKOUST, 1.5)
	# palcát
	var hand := Vector2(15 + p.weapon * 8, -26 + b - p.weapon * 6)
	limb(ci, Vector2(10, -32 + b), hand, 6, _tint(OCEL.darkened(0.15), p))
	ci.draw_line(hand, hand + Vector2(4 + p.weapon * 5, -14 + p.weapon * 10), INKOUST, 4)
	blob(ci, hand + Vector2(4 + p.weapon * 5, -14 + p.weapon * 10), 4.0, OCEL.darkened(0.2))
	# hlava v červené kápi s kovovou čelenkou
	blob(ci, Vector2(2, -42 + b), 7.0, _tint(KUZE, p))
	poly(ci, PackedVector2Array([Vector2(-10, -40 + b), Vector2(10, -40 + b), Vector2(6, -52 + b), Vector2(-4, -56 + b), Vector2(-9, -48 + b)]), _tint(CIHLOVA, p))
	ci.draw_line(Vector2(-10, -42 + b), Vector2(10, -42 + b), OCEL, 3)
	ci.draw_circle(Vector2(6, -41 + b), 1.2, INKOUST)


# ---------------------------------------------------------------- budovy

static func flag(ci: CanvasItem, base: Vector2, t: float, size := 1.0) -> void:
	ci.draw_line(base, base + Vector2(0, -34 * size), INKOUST, 3)
	var pts := PackedVector2Array()
	var top := base + Vector2(0, -34 * size)
	for i in 7:
		var x := i * 4.0 * size
		pts.append(top + Vector2(x, sin(t * 6.0 - i * 0.9) * 2.0 * (i / 6.0)))
	for i in range(6, -1, -1):
		var x := i * 4.0 * size
		var w := (12.0 - i * 1.2) * size
		pts.append(top + Vector2(x, w + sin(t * 6.0 - i * 0.9) * 2.0 * (i / 6.0)))
	poly(ci, pts, MODROTISK, 1.5)


static func level_marks(ci: CanvasItem, pos: Vector2, level: int) -> void:
	# štítek s počtem zářezů I / II / III
	var w := 10.0 + level * 8.0
	rect(ci, Rect2(pos + Vector2(-w * 0.5, -8), Vector2(w, 14)), SMETANA, 1.5)
	for i in level:
		var x := pos.x - (level - 1) * 4.0 + i * 8.0
		ci.draw_line(Vector2(x, pos.y - 5), Vector2(x, pos.y + 4), INKOUST, 2.5)


static func draw_tower(ci: CanvasItem, type: String, level: int, foot: Vector2, t: float, release: float, door: float) -> void:
	ci.draw_set_transform(foot, 0.0, Vector2.ONE)
	match type:
		"archer":
			_archer(ci, level, t, release)
		"mage":
			_mage(ci, level, t, release)
		"catapult":
			_catapult(ci, level, t, release)
		"barracks":
			_barracks(ci, level, t, door)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _stone_base(ci: CanvasItem, w: float) -> void:
	for i in 5:
		var x := -w * 0.5 + i * w / 5.0
		rect(ci, Rect2(Vector2(x, -14), Vector2(w / 5.0 - 2, 14)), Color8(190, 180, 160), 1.5)


static func _archer(ci: CanvasItem, level: int, t: float, release: float) -> void:
	var lift := 10.0 if level >= 3 else 0.0
	if level >= 3:
		_stone_base(ci, 90)
	# čtyři trámy
	for x in [-38.0, -16.0, 16.0, 38.0]:
		var w := 7.0 if level == 1 else 9.0
		limb(ci, Vector2(x * 0.8, -lift), Vector2(x * 0.62, -96 - lift), w, KASTAN)
	if level >= 2:
		ci.draw_line(Vector2(-30, -20 - lift), Vector2(24, -80 - lift), INKOUST, 5)
		ci.draw_line(Vector2(-30, -20 - lift), Vector2(24, -80 - lift), KASTAN.lightened(0.15), 3)
		ci.draw_line(Vector2(30, -20 - lift), Vector2(-24, -80 - lift), INKOUST, 5)
		ci.draw_line(Vector2(30, -20 - lift), Vector2(-24, -80 - lift), KASTAN.lightened(0.15), 3)
	# plošina
	rect(ci, Rect2(Vector2(-46, -104 - lift), Vector2(92, 10)), KASTAN.lightened(0.1))
	# lučištník za nízkou balustrádou
	var y0 := -104.0 - lift
	var draw_k := clampf(release, 0.0, 1.0)
	blob(ci, Vector2(-2, y0 - 26), 6.0, KUZE)
	poly(ci, PackedVector2Array([Vector2(-9, y0 - 30), Vector2(6, y0 - 30), Vector2(4, y0 - 40), Vector2(-6, y0 - 37)]), OCEL)
	poly(ci, PackedVector2Array([Vector2(-8, y0), Vector2(6, y0), Vector2(5, y0 - 20), Vector2(-7, y0 - 20)]), MODROTISK)
	# luk – při vypuštění se tětiva napne a povolí
	var bow := Vector2(14, y0 - 18)
	ci.draw_arc(bow, 12.0, -1.3, 1.3, 10, INKOUST, 4)
	ci.draw_arc(bow, 12.0, -1.3, 1.3, 10, KASTAN, 2)
	var pull := -8.0 * (1.0 - absf(draw_k * 2.0 - 1.0)) if release > 0.0 else 0.0
	ci.draw_line(bow + Vector2(cos(-1.3), sin(-1.3)) * 12, bow + Vector2(pull + 3, 0), SMETANA, 1.2)
	ci.draw_line(bow + Vector2(cos(1.3), sin(1.3)) * 12, bow + Vector2(pull + 3, 0), SMETANA, 1.2)
	# balustráda
	rect(ci, Rect2(Vector2(-46, y0 - 12), Vector2(92, 12)), KASTAN.lightened(0.2))
	for x in range(-40, 44, 12):
		ci.draw_line(Vector2(x, y0 - 12), Vector2(x, y0), INKOUST, 1.5)
	# stříška
	var roof := PackedVector2Array([Vector2(-54, y0 - 44), Vector2(54, y0 - 44), Vector2(30, y0 - 70), Vector2(-30, y0 - 70)])
	poly(ci, roof, MODROTISK if level >= 2 else MED)
	flag(ci, Vector2(0, y0 - 70), t)
	# jablko u nohy trámu
	blob(ci, Vector2(30, -4), 4.0, CIHLOVA, 1.5)
	if level >= 3:
		blob(ci, Vector2(0, y0 - 6), 8.0, MODROTISK)
		ci.draw_circle(Vector2(0, y0 - 6), 3.0, SMETANA)
	level_marks(ci, Vector2(-30, -60 - lift), level)


static func _mage(ci: CanvasItem, level: int, t: float, release: float) -> void:
	if level >= 3:
		_stone_base(ci, 84)
	var lift := 10.0 if level >= 3 else 0.0
	# asymetrická omítnutá věž
	poly(ci, PackedVector2Array([Vector2(-36, -lift), Vector2(32, -lift), Vector2(26, -104 - lift), Vector2(-28, -112 - lift)]), SMETANA)
	if level >= 2:
		for y in [-30.0, -70.0]:
			ci.draw_line(Vector2(-34, y - lift), Vector2(30, y - lift), KASTAN, 4)
	# světlý otvor s mágem
	var o := Vector2(-2, -72 - lift)
	poly(ci, PackedVector2Array([o + Vector2(-14, 20), o + Vector2(14, 20), o + Vector2(14, -6), o + Vector2(0, -16), o + Vector2(-14, -6)]), MED.lightened(0.4))
	blob(ci, o + Vector2(0, -2), 5.5, KUZE)
	poly(ci, PackedVector2Array([o + Vector2(-8, 20), o + Vector2(8, 20), o + Vector2(5, 4), o + Vector2(-5, 4)]), MODROTISK)
	# kouzlo při seslání
	if release > 0.0:
		var k := 1.0 - absf(release * 2.0 - 1.0)
		ci.draw_circle(o + Vector2(12, 2), 3.0 + 7.0 * k, Color(0.55, 0.75, 1.0, 0.45 + 0.4 * k))
		ci.draw_circle(o + Vector2(12, 2), 2.0 + 3.0 * k, Color(0.95, 0.98, 1.0, 0.9))
	# měděný klobouk střechy
	var hat := PackedVector2Array([Vector2(-44, -104 - lift), Vector2(40, -98 - lift), Vector2(10, -128 - lift), Vector2(18, -158 - lift), Vector2(-6, -134 - lift)])
	poly(ci, hat, Color8(178, 102, 52))
	flag(ci, Vector2(18, -156 - lift), t, 0.8)
	# koště u vchodu a dveře
	rect(ci, Rect2(Vector2(-12, -26 - lift), Vector2(18, 26)), KASTAN)
	ci.draw_line(Vector2(20, -lift), Vector2(28, -36 - lift), KASTAN, 3)
	poly(ci, PackedVector2Array([Vector2(16, -lift), Vector2(26, -lift), Vector2(22, -10 - lift)]), MED, 1.2)
	if level >= 3:
		blob(ci, Vector2(-20, -50 - lift), 7.0, MODROTISK)
		ci.draw_circle(Vector2(-20, -50 - lift), 2.5, SMETANA)
	level_marks(ci, Vector2(-22, -92 - lift), level)


static func _catapult(ci: CanvasItem, level: int, t: float, release: float) -> void:
	if level >= 3:
		_stone_base(ci, 110)
	var lift := 10.0 if level >= 3 else 0.0
	# nízký rám s koly
	rect(ci, Rect2(Vector2(-50, -30 - lift), Vector2(100, 14)), KASTAN)
	blob(ci, Vector2(-34, -12 - lift), 12.0, KASTAN.darkened(0.15))
	blob(ci, Vector2(34, -12 - lift), 12.0, KASTAN.darkened(0.15))
	ci.draw_circle(Vector2(-34, -12 - lift), 3.0, INKOUST)
	ci.draw_circle(Vector2(34, -12 - lift), 3.0, INKOUST)
	# podpěry
	var w := 6.0 if level == 1 else 9.0
	limb(ci, Vector2(-14, -30 - lift), Vector2(0, -64 - lift), w, KASTAN.lightened(0.1))
	limb(ci, Vector2(14, -30 - lift), Vector2(0, -64 - lift), w, KASTAN.lightened(0.1))
	# rameno se lžící: klid vzadu, švih dopředu
	var ang := lerpf(-2.6, -0.9, _swing(release))
	var pivot := Vector2(0, -64 - lift)
	var tip := pivot + Vector2(cos(ang), sin(ang)) * 70.0
	limb(ci, pivot + (pivot - tip) * 0.25, tip, 6, KASTAN.lightened(0.2))
	blob(ci, tip, 9.0, KASTAN.darkened(0.2))
	if release <= 0.0 or release > 0.9:
		blob(ci, tip + Vector2(0, -4), 6.0, Color8(130, 125, 115))
	# trpaslík obsluha
	var d := Vector2(40, -30 - lift)
	poly(ci, PackedVector2Array([d + Vector2(-8, 0), d + Vector2(8, 0), d + Vector2(7, -16), d + Vector2(-7, -16)]), MODROTISK)
	blob(ci, d + Vector2(0, -21), 6.0, KUZE)
	poly(ci, PackedVector2Array([d + Vector2(-6, -18), d + Vector2(6, -18), d + Vector2(0, -8)]), MED, 1.2)
	flag(ci, Vector2(-48, -30 - lift), t, 0.8)
	if level >= 2:
		ci.draw_line(Vector2(-50, -44 - lift), Vector2(-14, -30 - lift), INKOUST, 4)
		ci.draw_line(Vector2(50, -44 - lift), Vector2(14, -30 - lift), INKOUST, 4)
	if level >= 3:
		blob(ci, Vector2(0, -36 - lift), 7.0, MODROTISK)
		ci.draw_circle(Vector2(0, -36 - lift), 2.5, SMETANA)
	level_marks(ci, Vector2(-30, -52 - lift), level)


static func _swing(release: float) -> float:
	if release <= 0.0:
		return 0.0
	return clampf(release * 3.0, 0.0, 1.0) if release < 0.6 else clampf(1.0 - (release - 0.6) * 2.5, 0.0, 1.0)


static func _barracks(ci: CanvasItem, level: int, t: float, door: float) -> void:
	if level >= 3:
		_stone_base(ci, 120)
	var lift := 10.0 if level >= 3 else 0.0
	# obílená strážnice
	rect(ci, Rect2(Vector2(-56, -62 - lift), Vector2(112, 62)), SMETANA)
	if level >= 2:
		for x in [-56.0, 50.0]:
			rect(ci, Rect2(Vector2(x, -62 - lift), Vector2(6, 62)), KASTAN)
		ci.draw_line(Vector2(-56, -40 - lift), Vector2(56, -40 - lift), KASTAN, 4)
	# klenutý vchod s dveřmi
	var dw := 30.0
	var dpos := Vector2(-dw * 0.5, -40 - lift)
	ci.draw_rect(Rect2(dpos, Vector2(dw, 40)), INKOUST)
	ci.draw_circle(Vector2(0, -40 - lift), dw * 0.5, INKOUST)
	var open := clampf(door, 0.0, 1.0)
	var leaf := dw * 0.5 * (1.0 - open * 0.85)
	ci.draw_rect(Rect2(Vector2(-dw * 0.5, -40 - lift), Vector2(leaf, 40)), KASTAN)
	ci.draw_rect(Rect2(Vector2(dw * 0.5 - leaf, -40 - lift), Vector2(leaf, 40)), KASTAN)
	# doškovou střechu tvoří velké trsy
	var roof := PackedVector2Array([Vector2(-70, -58 - lift), Vector2(70, -58 - lift), Vector2(44, -112 - lift), Vector2(-44, -112 - lift)])
	poly(ci, roof, MED)
	for x in [-50.0, -20.0, 10.0, 40.0]:
		ci.draw_line(Vector2(x, -60 - lift), Vector2(x * 0.7, -104 - lift), MED.darkened(0.25), 2)
	# štít s květem
	blob(ci, Vector2(0, -84 - lift), 10.0, MODROTISK)
	for i in 5:
		var a := TAU * i / 5.0
		ci.draw_circle(Vector2(0, -84 - lift) + Vector2(cos(a), sin(a)) * 4.0, 2.5, SMETANA)
	# ponožky na šňůře
	ci.draw_line(Vector2(36, -30 - lift), Vector2(64, -36 - lift), INKOUST, 1)
	rect(ci, Rect2(Vector2(44, -34 - lift), Vector2(5, 9)), CIHLOVA, 1)
	rect(ci, Rect2(Vector2(54, -36 - lift), Vector2(5, 9)), MODROTISK, 1)
	flag(ci, Vector2(-62, -58 - lift), t)
	level_marks(ci, Vector2(-34, -24 - lift), level)


# ---------------------------------------------------------------- mapa

static func empty_slot(ci: CanvasItem, foot: Vector2, hl: float) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(foot + Vector2(cos(a) * 56, sin(a) * 24))
	ci.draw_colored_polygon(pts, Color8(176, 132, 82).lerp(SMETANA, hl * 0.35))
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, INKOUST.lerp(MED, hl), 2.0 + hl * 2.0, true)
	for a in [0.6, 2.2, 3.6, 5.3]:
		var s := foot + Vector2(cos(a) * 46, sin(a) * 18)
		limb(ci, s, s + Vector2(0, -12), 3.5, KASTAN)


static func apple_tree(ci: CanvasItem, foot: Vector2, t: float) -> void:
	shadow(ci, foot, 110, 0.22)
	limb(ci, foot, foot + Vector2(-6, -120), 22, KASTAN)
	limb(ci, foot + Vector2(-4, -90), foot + Vector2(50, -150), 10, KASTAN)
	limb(ci, foot + Vector2(-4, -100), foot + Vector2(-60, -150), 10, KASTAN)
	var sway := sin(t * 0.8) * 2.0
	for c in [Vector2(-70, -170), Vector2(60, -175), Vector2(0, -215), Vector2(-40, -230), Vector2(45, -230), Vector2(0, -160)]:
		blob(ci, foot + c + Vector2(sway, 0), 62.0, LIST)
	for c in [Vector2(-80, -180), Vector2(30, -160), Vector2(60, -220), Vector2(-20, -250), Vector2(-50, -140), Vector2(90, -190), Vector2(5, -205)]:
		blob(ci, foot + c + Vector2(sway, 0), 7.0, CIHLOVA, 1.5)


static func wheat(ci: CanvasItem, rect_area: Rect2, t: float) -> void:
	var edge := PackedVector2Array()
	var r := rect_area
	for i in 13:   # levý okraj shora dolů
		edge.append(Vector2(r.position.x + 10.0 + sin(i * 1.7) * 12.0, r.position.y + r.size.y * i / 12.0))
	for i in range(1, 13):   # spodní okraj zleva doprava
		edge.append(Vector2(r.position.x + r.size.x * i / 12.0, r.end.y - 8.0 + sin(i * 2.3) * 10.0))
	edge.append(Vector2(r.end.x, r.position.y))
	ci.draw_colored_polygon(edge, MED.darkened(0.08))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 260:
		var p := rect_area.position + Vector2(rng.randf() * rect_area.size.x, rng.randf() * rect_area.size.y)
		var sway := sin(t * 1.6 + p.x * 0.02 + p.y * 0.01) * 3.0
		ci.draw_line(p, p + Vector2(sway, -14), MED.lightened(0.15), 2)
		ci.draw_circle(p + Vector2(sway, -14), 2.2, MED.lightened(0.3))


static func scarecrow(ci: CanvasItem, foot: Vector2, t: float) -> void:
	shadow(ci, foot, 26)
	var sway := sin(t * 1.3) * 0.08
	ci.draw_set_transform(foot, sway, Vector2.ONE)
	limb(ci, Vector2(0, 0), Vector2(0, -92), 5, KASTAN)
	limb(ci, Vector2(-36, -62), Vector2(36, -62), 5, KASTAN)
	poly(ci, PackedVector2Array([Vector2(-16, -36), Vector2(16, -36), Vector2(12, -70), Vector2(-12, -70)]), Color8(120, 80, 60))
	blob(ci, Vector2(0, -80), 11.0, PISEK)
	ci.draw_circle(Vector2(-4, -82), 1.6, INKOUST)
	ci.draw_circle(Vector2(4, -82), 1.6, INKOUST)
	poly(ci, PackedVector2Array([Vector2(-22, -86), Vector2(22, -86), Vector2(6, -96), Vector2(2, -120), Vector2(-6, -96)]), Color8(110, 70, 50))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- střely a efekty

static func arrow(ci: CanvasItem, pos: Vector2, dir: Vector2) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	ci.draw_line(pos - d * 14, pos, INKOUST, 3.5)
	ci.draw_line(pos - d * 14, pos, KASTAN.lightened(0.3), 1.8)
	var n := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([pos + d * 5, pos - n * 3, pos + n * 3]), INKOUST)


static func magic(ci: CanvasItem, pos: Vector2, t: float) -> void:
	ci.draw_circle(pos, 9.0 + sin(t * 20.0) * 1.5, Color(0.5, 0.7, 1.0, 0.35))
	ci.draw_circle(pos, 5.0, Color(0.75, 0.88, 1.0, 0.95))
	ci.draw_circle(pos, 2.5, Color.WHITE)


static func stone(ci: CanvasItem, pos: Vector2, height: float) -> void:
	shadow(ci, pos + Vector2(0, height), 7, 0.25)
	blob(ci, pos, 7.0, Color8(130, 125, 115), 1.8)


static func impact(ci: CanvasItem, pos: Vector2, k: float, radius: float) -> void:
	var a := 1.0 - k
	ci.draw_circle(pos, radius * (0.3 + 0.7 * k), Color(0.95, 0.8, 0.45, 0.35 * a))
	ci.draw_arc(pos, radius * (0.3 + 0.7 * k), 0, TAU, 40, Color(0.35, 0.25, 0.15, 0.7 * a), 3)
	for i in 8:
		var ang := TAU * i / 8.0
		ci.draw_circle(pos + Vector2(cos(ang), sin(ang) * 0.5) * radius * 0.6 * k, 4.0 * a, Color(0.45, 0.35, 0.2, a))


static func magic_hit(ci: CanvasItem, pos: Vector2, k: float) -> void:
	var a := 1.0 - k
	ci.draw_arc(pos, 6 + 18 * k, 0, TAU, 24, Color(0.6, 0.8, 1.0, a), 3)
	ci.draw_circle(pos, 6 * a, Color(1, 1, 1, a))
