class_name Flore
extends RefCounted
## Formes du décor, communes à toutes les planètes ; chacune leur donne ses deux couleurs.
## Par sommet : rouge = mélange des deux couleurs, vert = clarté, alpha 0 = lumineux.

static var _faites := {}


## sorte : rang dans Semis ; rang : variante, choisie par Monde.
static func maille(sorte: int, rang: int) -> Mesh:
	var famille := "rocher" if sorte == Semis.ROCHER else ("touffe" if sorte in [Semis.TOUFFE, Semis.TOUFFE_2] else "arbre")
	var cle := "%s%d" % [famille, rang]
	if not _faites.has(cle):
		var st := Maille.debut()
		match famille:
			"rocher":
				[_bloc, _dalle, _colonnes, _eclats, _aiguilles, _pyramides, _pore][rang].call(st)
			"touffe":
				[_herbe, _fougere, _boules, _petits_cristaux, _petits_champignons, _lames, _brins_verre, _petite_fractale, _poils, _racines][rang].call(st)
			_:
				[_champignon, _glacon, _cactus, _bulbe, _conifere, _palmier, _ballon, _corail, _fleur, _parasol, _cristal, _arbre_mort, _grande_lame, _arbre_verre, _arbre_fractal, _vrille, _arbre_retourne][rang].call(st)
		_faites[cle] = st.commit()
	return _faites[cle]


static func _c(melange: float, clarte: float, lueur := false) -> Color:
	return Color(melange, clarte, 0.0, 0.0 if lueur else 1.0)


## Branche à pans entre deux points.
static func _branche(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, pans := 5) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
	var z := x.cross(y)
	for i in pans:
		var u := x * cos(i * TAU / pans) + z * sin(i * TAU / pans)
		var v := x * cos((i + 1) * TAU / pans) + z * sin((i + 1) * TAU / pans)
		if r1 > 0.005:
			Maille.quad(st, a + u * r0, a + v * r0, b + v * r1, b + u * r1, col, (a + b) * 0.5)
		else:
			Maille.tri(st, a + u * r0, a + v * r0, b, col, a.lerp(b, 0.3))


## Feuille visible des deux côtés.
static func _feuille(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	var m := (a + b + c) / 3.0
	Maille.tri(st, a, b, c, col, m - n)
	Maille.tri(st, a, b, c, Color(col.r, col.g * 0.8, col.b, col.a), m + n)


# --- Rochers ---

static func _bloc(st: SurfaceTool) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var tours: Array = []
	for t: Array in [[-0.35, 0.85], [0.25, 1.0], [0.72, 0.6]]:
		var a := PackedVector3Array()
		for i in 6:
			var an: float = (i + g.randf_range(-0.25, 0.25)) * TAU / 6.0
			var l: float = t[1] * g.randf_range(0.8, 1.1)
			a.append(Vector3(cos(an) * l, t[0] + g.randf_range(-0.1, 0.1), sin(an) * l))
		tours.append(a)
	for i in 6:
		var j := (i + 1) % 6
		for t in 2:
			Maille.quad(st, tours[t][i], tours[t][j], tours[t + 1][j], tours[t + 1][i], _c(0.3, 0.95), Vector3.ZERO)
		Maille.tri(st, tours[2][i], tours[2][j], Vector3(0.1, 1.0, -0.05), _c(0.8, 1.0), Vector3.ZERO)


static func _dalle(st: SurfaceTool) -> void:
	Maille.tour(st, Vector3.ZERO, [[-0.3, 1.0, 0.8], [0.12, 1.1, 0.85], [0.3, 0.95, 0.7]], _c(0.2, 0.9))
	Maille.tour(st, Vector3(0.2, 0, 0.1), [[0.28, 0.8, 0.6], [0.55, 0.85, 0.62], [0.66, 0.7, 0.5]], _c(0.6, 1.0), 5)
	Maille.tour(st, Vector3(-0.1, 0, 0.05), [[0.64, 0.5, 0.42], [0.86, 0.46, 0.4]], _c(1.0, 0.95), 5)


static func _colonnes(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 1.9], [0.62, 0.1, 1.35], [-0.55, 0.32, 1.0], [0.1, -0.62, 1.5], [0.42, 0.68, 0.7], [-0.5, -0.4, 0.55]]:
		Maille.tour(st, Vector3(x[0], 0, x[1]), [[-0.4, 0.33, 0.33], [x[2], 0.33, 0.33]], _c(x[2] * 0.45, 0.92 + 0.04 * x[2]))


static func _eclats(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.4, 1.7, 0.2], [0.4, 0.2, 0.9, 1.0, 0.5], [-0.4, 0.1, -0.8, 1.1, -0.2], [0.1, -0.4, 0.1, 0.9, -0.7]]:
		var a := Vector3(x[0], -0.2, x[1])
		var b := a + Vector3(x[2], x[3], x[4])
		_branche(st, a, a.lerp(b, 0.55), 0.30, 0.36, _c(0.3, 0.9), 4)
		_branche(st, a.lerp(b, 0.55), b, 0.36, 0.0, _c(0.9, 1.0), 4)


# --- Touffes ---

static func _herbe(st: SurfaceTool) -> void:
	for i in 6:
		var an := i * TAU / 6.0 + (0.3 if i % 2 else 0.0)
		var dir := Vector3(cos(an), 0, sin(an))
		var cote := Vector3(-dir.z, 0, dir.x) * 0.075
		var pointe := dir * (0.42 if i % 2 else 0.28) + Vector3.UP * (0.55 if i % 2 else 0.85)
		_feuille(st, dir * 0.1 - cote, dir * 0.1 + cote, pointe, _c(0.0 if i % 2 else 0.7, 0.9))


static func _fougere(st: SurfaceTool) -> void:
	for i in 5:
		var an := i * TAU / 5.0
		var dir := Vector3(cos(an), 0, sin(an))
		var cote := Vector3(-dir.z, 0, dir.x) * 0.20
		var coude := dir * 0.45 + Vector3.UP * 0.55
		var bout := dir * 0.95 + Vector3.UP * 0.28
		_feuille(st, dir * 0.05, coude - cote, coude + cote, _c(0.1, 0.8))
		_feuille(st, coude + cote, coude - cote, bout, _c(0.5, 0.95))


static func _boules(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.34], [0.42, 0.15, 0.22], [-0.3, 0.3, 0.26], [-0.1, -0.4, 0.18]]:
		var r: float = x[2]
		Maille.tour(st, Vector3(x[0], 0, x[1]), [[-0.05, r * 0.7, r * 0.7], [r * 0.7, r, r], [r * 1.5, r * 0.6, r * 0.6], [r * 1.75, r * 0.1, r * 0.1]], _c(r * 2.4, 0.95))


static func _petits_cristaux(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.1, 0.8, 0.0], [0.15, 0.1, 0.35, 0.5, 0.15], [-0.15, 0.05, -0.3, 0.55, 0.2], [0.0, -0.15, 0.05, 0.45, -0.35]]:
		var a := Vector3(x[0], -0.05, x[1])
		var b := a + Vector3(x[2], x[3], x[4])
		_branche(st, a, a.lerp(b, 0.6), 0.07, 0.10, _c(0.2, 0.9), 4)
		_branche(st, a.lerp(b, 0.6), b, 0.10, 0.0, _c(1.0, 1.0, x[3] > 0.7), 4)


static func _petits_champignons(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.5], [0.3, 0.12, 0.32], [-0.22, 0.24, 0.38]]:
		var h: float = x[2]
		var c := Vector3(x[0], 0, x[1])
		Maille.tour(st, c, [[-0.05, 0.05, 0.05], [h, 0.035, 0.035]], _c(0.0, 0.9), 4)
		Maille.tour(st, c, [[h - 0.04, h * 0.5, h * 0.5], [h + 0.07, h * 0.42, h * 0.42], [h + 0.16, 0.04, 0.04]], _c(1.0, 1.0), 5)


# --- Arbres ---

static func _champignon(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0.12, 1.6, 0), 0.26, 0.15, _c(0.0, 0.95), 6)
	_branche(st, Vector3(0.12, 1.6, 0), Vector3(0.3, 3.1, 0), 0.15, 0.12, _c(0.0, 0.9), 6)
	Maille.tour(st, Vector3(0.3, 0, 0), [[2.75, 1.45, 1.45], [3.35, 1.15, 1.15], [3.85, 0.45, 0.45], [3.95, 0.08, 0.08]], _c(1.0, 0.95))
	Maille.tour(st, Vector3(0.3, 0, 0), [[2.72, 1.2, 1.2], [2.76, 1.2, 1.2]], _c(0.4, 1.0, true))


static func _glacon(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.1, 3.4, 0.0, 0.42], [0.55, 0.2, 0.8, 2.2, 0.15, 0.30], [-0.45, 0.4, -0.8, 1.9, 0.3, 0.28], [0.05, -0.55, 0.2, 1.5, -0.35, 0.26]]:
		var a := Vector3(x[0], 0, x[1])
		var b := a + Vector3(x[2], x[3], x[4])
		_branche(st, a, a.lerp(b, 0.45), x[5] * 0.75, x[5], _c(0.2, 0.95))
		_branche(st, a.lerp(b, 0.45), b, x[5], 0.0, _c(0.9, 1.0))


static func _cactus(st: SurfaceTool) -> void:
	Maille.tour(st, Vector3.ZERO, [[0.0, 0.26, 0.26], [0.5, 0.34, 0.34], [2.2, 0.32, 0.32], [2.7, 0.14, 0.14]], _c(0.0, 0.8))
	Maille.tour(st, Vector3(0.62, 0, 0), [[0.95, 0.12, 0.12], [1.15, 0.19, 0.19], [1.9, 0.18, 0.18], [2.1, 0.08, 0.08]], _c(0.05, 0.9))
	Maille.tour(st, Vector3(-0.58, 0, 0.1), [[0.65, 0.12, 0.12], [0.85, 0.18, 0.18], [1.45, 0.17, 0.17], [1.65, 0.08, 0.08]], _c(0.0, 0.72))
	_branche(st, Vector3(-0.6, 0.85, 0.05), Vector3(0.65, 1.12, 0), 0.12, 0.12, _c(0.0, 0.8))
	Maille.tour(st, Vector3.ZERO, [[2.66, 0.10, 0.10], [2.86, 0.18, 0.18], [2.95, 0.04, 0.04]], _c(1.0, 1.0), 5)


static func _bulbe(st: SurfaceTool) -> void:
	Maille.tour(st, Vector3.ZERO, [[0.0, 0.34, 0.34], [0.5, 0.16, 0.16], [2.0, 0.10, 0.10]], _c(0.0, 0.7), 5)
	Maille.tour(st, Vector3.ZERO, [[1.9, 0.12, 0.12], [2.25, 0.55, 0.55], [2.75, 0.62, 0.62], [3.15, 0.30, 0.30]], _c(1.0, 1.0, true))
	Maille.tour(st, Vector3.ZERO, [[3.10, 0.34, 0.34], [3.35, 0.20, 0.20], [3.7, 0.03, 0.03]], _c(0.1, 0.8))


static func _conifere(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0, 1.0, 0), 0.20, 0.15, _c(1.0, 0.5))
	for k in 4:
		var y := 0.7 + k * 0.78
		var r := 1.15 - k * 0.24
		Maille.tour(st, Vector3.ZERO, [[y, r, r], [y + 0.12, r * 0.92, r * 0.92], [y + 1.15, 0.06, 0.06]], _c(k * 0.18, 0.75 + 0.07 * k), 6)


static func _palmier(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0.25, 1.5, 0), 0.20, 0.14, _c(1.0, 0.55))
	_branche(st, Vector3(0.25, 1.5, 0), Vector3(0.75, 3.1, 0), 0.14, 0.10, _c(1.0, 0.62))
	var c := Vector3(0.75, 3.1, 0)
	for i in 7:
		var an := i * TAU / 7.0
		var dir := Vector3(cos(an), 0, sin(an))
		var cote := Vector3(-dir.z, 0, dir.x) * 0.26
		var coude := c + dir * 0.85 + Vector3.UP * 0.32
		_feuille(st, c, coude - cote, coude + cote, _c(0.0, 0.85))
		_feuille(st, coude + cote, coude - cote, c + dir * 1.75 - Vector3.UP * 0.45, _c(0.25, 0.95))


static func _ballon(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 2.9, 0.85], [0.75, 0.35, 1.9, 0.52], [-0.6, 0.5, 2.2, 0.42]]:
		var c := Vector3(x[0], 0, x[1])
		var h: float = x[2]
		var r: float = x[3]
		_branche(st, Vector3(x[0] * 0.2, 0, x[1] * 0.2), c + Vector3.UP * (h - r * 0.8), 0.09, 0.04, _c(0.0, 0.7), 4)
		Maille.tour(st, c, [[h - r, r * 0.3, r * 0.3], [h - r * 0.5, r * 0.88, r * 0.88], [h + r * 0.2, r, r], [h + r * 0.75, r * 0.62, r * 0.62], [h + r, r * 0.1, r * 0.1]], _c(1.0, 0.8 + r * 0.2), 7)


static func _corail(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0, 0.9, 0), 0.26, 0.2, _c(0.1, 0.8))
	for i in 5:
		var an := i * TAU / 5.0
		var dir := Vector3(cos(an), 0, sin(an))
		var m := Vector3(0, 0.8, 0) + dir * 0.6 + Vector3.UP * (0.6 + 0.2 * (i % 3))
		_branche(st, Vector3(0, 0.75, 0), m, 0.16, 0.13, _c(0.35, 0.85), 4)
		var b := m + Vector3.UP * (0.8 + 0.35 * (i % 2)) + dir * 0.15
		_branche(st, m, b, 0.13, 0.10, _c(0.7, 0.95), 4)
		Maille.tour(st, b, [[-0.02, 0.12, 0.12], [0.12, 0.17, 0.17], [0.22, 0.05, 0.05]], _c(1.0, 1.0, i % 2 == 0), 5)


static func _fleur(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0.1, 2.4, 0), 0.13, 0.08, _c(0.0, 0.7))
	_feuille(st, Vector3(0.03, 0.8, 0), Vector3(0.7, 1.2, 0.2), Vector3(0.6, 1.0, -0.25), _c(0.0, 0.85))
	_feuille(st, Vector3(0.03, 1.2, 0), Vector3(-0.65, 1.6, 0.25), Vector3(-0.6, 1.4, -0.2), _c(0.0, 0.8))
	var c := Vector3(0.1, 2.4, 0)
	for i in 6:
		var an := i * TAU / 6.0
		var bn := an + TAU / 12.0
		var cn := an - TAU / 12.0
		var bout := c + Vector3(cos(an) * 1.15, 0.45, sin(an) * 1.15)
		_feuille(st, c, c + Vector3(cos(cn) * 0.6, 0.35, sin(cn) * 0.6), bout, _c(1.0, 0.9))
		_feuille(st, c, bout, c + Vector3(cos(bn) * 0.6, 0.35, sin(bn) * 0.6), _c(0.85, 1.0))
	Maille.tour(st, c, [[-0.05, 0.12, 0.12], [0.16, 0.24, 0.24], [0.34, 0.08, 0.08]], _c(0.3, 1.0, true), 5)


static func _parasol(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0, 2.0, 0), 0.18, 0.12, _c(1.0, 0.55))
	for i in 4:
		var an := i * TAU / 4.0 + 0.4
		_branche(st, Vector3(0, 1.8, 0), Vector3(cos(an) * 0.9, 2.75, sin(an) * 0.9), 0.08, 0.05, _c(1.0, 0.6), 4)
	Maille.tour(st, Vector3.ZERO, [[2.65, 1.5, 1.5], [2.85, 1.65, 1.65], [3.1, 1.1, 1.1], [3.22, 0.3, 0.3]], _c(0.0, 0.9), 8)
	Maille.tour(st, Vector3(0.3, 0, 0.2), [[3.1, 0.7, 0.7], [3.3, 0.8, 0.8], [3.5, 0.3, 0.3]], _c(0.3, 1.0), 7)


static func _cristal(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 0.25, 3.0, 0.1, 0.48], [0.5, 0.3, 0.9, 1.7, 0.5, 0.32], [-0.5, 0.0, -1.0, 2.0, -0.2, 0.34], [0.0, -0.5, 0.1, 1.2, -0.7, 0.26]]:
		var a := Vector3(x[0], -0.1, x[1])
		var b := a + Vector3(x[2], x[3], x[4])
		_branche(st, a, a.lerp(b, 0.78), x[5] * 0.85, x[5], _c(0.15, 0.95), 6)
		_branche(st, a.lerp(b, 0.78), b, x[5], 0.0, _c(1.0, 1.0, x[5] > 0.4), 6)


static func _arbre_mort(st: SurfaceTool) -> void:
	_branche(st, Vector3.ZERO, Vector3(0.1, 1.5, 0), 0.24, 0.15, _c(0.0, 0.6))
	_branche(st, Vector3(0.1, 1.5, 0), Vector3(-0.15, 2.7, 0.1), 0.15, 0.0, _c(0.1, 0.65), 4)
	for x: Array in [[0.9, 1.0, 2.0, 0.3], [-0.9, 1.25, 2.2, -0.2], [0.1, 1.45, 2.5, 0.9], [0.5, 1.7, 2.9, -0.5]]:
		_branche(st, Vector3(0.07, x[1], 0), Vector3(x[0], x[2], x[3]), 0.10, 0.0, _c(0.2, 0.7), 4)


# --- Formes des anomalies ---

## Magnétisme : pointes serrées, comme de la limaille.
static func _aiguilles(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 2.1], [0.55, 0.1, 1.4], [-0.5, 0.25, 1.6], [0.1, -0.55, 1.1], [0.2, 0.6, 0.9], [-0.35, -0.4, 0.8]]:
		_branche(st, Vector3(x[0], -0.3, x[1]), Vector3(x[0] * 1.15, x[2], x[1] * 1.15), 0.34, 0.0, _c(x[2] * 0.4, 0.95))


## Lames dans le plan du champ (axe z).
static func _lames(st: SurfaceTool) -> void:
	for x: Array in [[-0.22, 0.0, 0.9], [0.0, 0.12, 1.25], [0.2, -0.1, 0.75]]:
		var h: float = x[2]
		var a := Vector3(x[0], -0.05, x[1])
		Maille.prisme(st, [a + Vector3(0, 0, -0.10), a + Vector3(0, 0, 0.12), a + Vector3(0, h * 0.6, 0.26), a + Vector3(0, h * 0.6, 0.02)], Vector3(0.018, 0, 0), _c(0.15, 0.95))
		Maille.prisme(st, [a + Vector3(0, h * 0.6, 0.02), a + Vector3(0, h * 0.6, 0.26), a + Vector3(0, h, 0.56), a + Vector3(0, h * 0.97, 0.50)], Vector3(0.014, 0, 0), _c(0.8, 1.0))


static func _grande_lame(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 4.6, 1.0], [-0.42, 0.35, 3.1, 0.7], [0.40, -0.25, 2.4, 0.6]]:
		var h: float = x[2]
		var l: float = x[3]
		var a := Vector3(x[0], 0, x[1])
		var bords: Array = [[-0.2, -0.30, 0.30], [h * 0.35, -0.38, 0.52], [h * 0.7, 0.0, 0.78], [h, 0.86, 0.92]]
		for k in 3:
			var p: Array = bords[k]
			var q: Array = bords[k + 1]
			Maille.prisme(st, [a + Vector3(0, p[0], p[1] * l), a + Vector3(0, p[0], p[2] * l), a + Vector3(0, q[0], q[2] * l), a + Vector3(0, q[0], q[1] * l)],
				Vector3(0.055 - k * 0.012, 0, 0), _c([0.0, 0.25, 0.9][k], 0.95))


## Cristallisation : branches droites, angles de 60 degrés.
static func _verre(st: SurfaceTool, a: Vector3, dir: Vector3, l: float, r: float, reste: int, tour: float) -> void:
	var b := a + dir * l
	_branche(st, a, b, r, r * 0.8, _c(0.25 + 0.2 * (2 - reste), 0.9), 6)
	if reste == 0:
		_branche(st, b, b + dir * r * 3.5, r * 0.8, 0.0, _c(1.0, 1.0, true), 6)
		return
	_verre(st, b, dir, l * 0.62, r * 0.7, 0, tour)
	var x := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.BACK).normalized()
	for k in 3:
		var cote := x.rotated(dir, tour + k * TAU / 3.0)
		_verre(st, a + dir * l * (0.62 + 0.16 * k), (dir * 0.5 + cote * 0.866).normalized(), l * 0.55, r * 0.62, reste - 1, tour + 1.0)


static func _arbre_verre(st: SurfaceTool) -> void:
	_verre(st, Vector3.ZERO, Vector3.UP, 2.2, 0.20, 2, 0.4)


static func _brins_verre(st: SurfaceTool) -> void:
	for x: Array in [[0.0, 0.0, 1.0], [0.22, 0.1, 0.6], [-0.16, 0.2, 0.75], [0.05, -0.24, 0.45]]:
		var a := Vector3(x[0], -0.05, x[1])
		var b := a + Vector3(0, x[2], 0)
		_branche(st, a, b, 0.05, 0.05, _c(0.3, 0.95), 4)
		_branche(st, b, b + Vector3(0, 0.14, 0), 0.05, 0.0, _c(1.0, 1.0, true), 4)


## Fractale : la même plante à toutes les tailles.
static func _rameau(st: SurfaceTool, a: Vector3, dir: Vector3, l: float, reste: int) -> void:
	var b := a + dir * l
	_branche(st, a, b, l * 0.10, l * 0.055, _c(0.12 * (3 - reste), 0.85), 4)
	if reste == 0:
		_branche(st, b, b + dir * l * 0.5, l * 0.30, 0.0, _c(1.0, 1.0), 4)
		return
	var x := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.BACK).normalized()
	for k in 3:
		_rameau(st, b, (dir * 0.62 + x.rotated(dir, k * TAU / 3.0 + reste) * 0.78).normalized(), l * 0.62, reste - 1)
	_rameau(st, b, dir, l * 0.62, reste - 1)


static func _arbre_fractal(st: SurfaceTool) -> void:
	_rameau(st, Vector3(0, -0.1, 0), Vector3.UP, 1.9, 2)


static func _petite_fractale(st: SurfaceTool) -> void:
	_rameau(st, Vector3(0, -0.03, 0), Vector3.UP, 0.42, 1)


static func _pyramides(st: SurfaceTool) -> void:
	_pyramide(st, Vector3(0, -0.3, 0), 1.1, 2)


static func _pyramide(st: SurfaceTool, c: Vector3, l: float, reste: int) -> void:
	Maille.tour(st, c, [[0.0, l, l], [l * 0.55, l * 0.55, l * 0.55]], _c(0.4 * (2 - reste) + 0.1, 0.95), 5)
	if reste == 0:
		return
	_pyramide(st, c + Vector3(0, l * 0.55, 0), l * 0.42, reste - 1)
	for k in 5:
		_pyramide(st, c + Vector3(cos(k * TAU / 5.0), 0, sin(k * TAU / 5.0)) * l * 0.82, l * 0.36, 0)


## Roche vivante : poils, vrilles et pores.
static func _poils(st: SurfaceTool) -> void:
	for i in 7:
		var an := i * 2.4
		var a := Vector3(cos(an), 0, sin(an)) * 0.09 * sqrt(i)
		var dir := Vector3(cos(an), 0, sin(an))
		var h := 0.9 + 0.35 * sin(i * 5.0)
		var b := a + Vector3(0, h * 0.7, 0) + dir * 0.10
		_branche(st, a, b, 0.030, 0.022, _c(0.1, 0.85), 3)
		_branche(st, b, b + Vector3(0, h * 0.25, 0) + dir * 0.32, 0.022, 0.0, _c(0.8, 1.0), 3)


static func _vrille(st: SurfaceTool) -> void:
	var a := Vector3(0, -0.2, 0)
	for i in 15:
		var t := (i + 1) / 15.0
		# Monte, puis s'enroule sur elle-même.
		var an := maxf(t - 0.42, 0.0) * 13.0
		var r := 0.95 * (1.25 - t)
		var b := Vector3(0.25 * sin(t * 5.0), t / 0.42 * 2.9, 0) if t <= 0.42 else Vector3(0.25 * sin(2.1) + 0.79 - cos(an) * r * 1.0, 2.9 + sin(an) * r, (t - 0.42) * 0.5)
		_branche(st, a, b, lerpf(0.32, 0.07, t), lerpf(0.30, 0.05, t), _c(t * 0.7, 0.9), 5)
		a = b
	Maille.tour(st, a, [[-0.16, 0.07, 0.07], [0.0, 0.2, 0.2], [0.16, 0.07, 0.07]], _c(1.0, 1.0, true), 5)


static func _pore(st: SurfaceTool) -> void:
	Maille.tour(st, Vector3.ZERO, [[-0.3, 1.15, 1.0], [0.25, 0.95, 0.85], [0.62, 0.55, 0.5]], _c(0.3, 0.95), 7)
	Maille.tour(st, Vector3.ZERO, [[0.58, 0.52, 0.47], [0.74, 0.40, 0.36]], _c(1.0, 1.0), 7)
	Maille.tour(st, Vector3.ZERO, [[0.73, 0.28, 0.25], [0.75, 0.27, 0.24]], _c(0.0, 0.25), 7)


## Pesanteur inversée : racines qui pendent sous les îles (posées la tête en bas), arbre dont la cime tire vers le ciel.
static func _racines(st: SurfaceTool) -> void:
	for i in 5:
		var an := i * 2.4
		var a := Vector3(cos(an), 0, sin(an)) * 0.18 * sqrt(i)
		var h := 1.0 + 0.8 * fposmod(i * 0.62, 1.0)
		var b := a * 1.5 + Vector3(0.1 * sin(an * 2.0), h * 0.55, 0.1)
		_branche(st, a, b, 0.05, 0.03, _c(0.1, 0.8), 3)
		_branche(st, b, a * 1.2 + Vector3(0, h, 0), 0.03, 0.0, _c(0.75, 0.95), 3)


static func _arbre_retourne(st: SurfaceTool) -> void:
	# Racines à l'air, tronc effilé, feuillage qui s'étire vers le haut.
	for i in 4:
		var an := i * TAU / 4.0
		var pied := Vector3(cos(an) * 0.75, -0.2, sin(an) * 0.75)
		_branche(st, pied, Vector3(0, 0.9, 0), 0.07, 0.10, _c(0.0, 0.75), 4)
	_branche(st, Vector3(0, 0.8, 0), Vector3(0.1, 2.3, 0), 0.13, 0.08, _c(0.1, 0.85), 5)
	for i in 7:
		var an := i * 2.4
		var l := 0.20 * sqrt(i)
		var a := Vector3(0.1 + cos(an) * l, 2.2 + 0.1 * i, sin(an) * l)
		_branche(st, Vector3(0.1, 2.2, 0), a, 0.04, 0.03, _c(0.1, 0.8), 3)
		_branche(st, a, a + Vector3(cos(an) * 0.15, 1.5 + 0.5 * sin(i * 3.0), sin(an) * 0.15), 0.17, 0.0, _c(0.5 + 0.07 * i, 0.95), 4)
