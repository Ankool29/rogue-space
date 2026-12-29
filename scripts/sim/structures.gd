class_name Structures
extends RefCounted
## Îles flottantes, arches et géodes : ce que le relief (une hauteur par point) ne peut pas porter.
## Au plus une par alvéole. Le contact se calcule sur les triangles affichés. Lecture seule après batir().

enum { ILE, ARCHE, GEODE }


class Objet:
	var genre := ILE
	var c := Vector3.UP  # centre, axes du plan tangent
	var u := Vector3.RIGHT
	var v := Vector3.BACK
	var taille := 60.0
	var alt := 0.0  # île : altitude du dessus ; géode : sol
	var decale := 0.0  # altitude à retirer pour choisir les couleurs
	var fond := 40.0  # île : épaisseur
	var phases := Vector3.ZERO
	var m := 6  # anneaux, ou pas le long de l'arche
	var n := 16  # secteurs, ou pas en largeur
	var large := 5.0
	var anneaux := PackedFloat32Array()
	var contour := PackedVector2Array()
	var haut := PackedVector3Array()
	var bas := PackedVector3Array()
	var trou := 0  # géode : secteurs manquants

	## Distance du bord dans la direction a.
	func bord(a: float) -> float:
		return taille * (1.0 + 0.16 * sin(2.0 * a + phases.x) + 0.10 * sin(3.0 * a + phases.y) + 0.06 * sin(5.0 * a + phases.z))

	func plan(d: Vector3, rayon: float) -> Vector2:
		return Vector2(d.dot(u), d.dot(v)) * (rayon / d.dot(c))

	func dir(p: Vector2, rayon: float) -> Vector3:
		return (c + (u * p.x + v * p.y) / rayon).normalized()

	func absente(i: int, j: int) -> bool:
		return genre == GEODE and i > 0 and j < trou


## Tableaux de sommets d'un groupe.
class Tableaux:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ecart := PackedFloat32Array()
	var centre := Vector3.ZERO


var alv: Alveoles
var rayon := 1500.0
var genre := ILE
var objets: Array[Objet] = []  # un par alvéole, ou null
var sommet := -1.0e9
var nombre := 0


func _init(m: Monde, taille: float, leger: float) -> void:
	rayon = m.rayon
	genre = {Monde.INVERSEE: ILE, Monde.MAGNETIQUE: ARCHE, Monde.CRISTALLINE: GEODE}[m.anomalie]
	var h := RandomNumberGenerator.new()
	h.seed = m.graine ^ 0x11e
	var espace: float = [h.randf_range(200.0, 320.0), 230.0, 270.0][genre] * taille
	alv = Alveoles.new(rayon, espace, m.graine + 5)
	objets.resize(alv.n)
	var part: float = [[0.45, 0.6, 0.85], [0.6, 0.45, 0.45], [0.3, 0.3, 0.35]][genre][m.force]
	for i in alv.n:
		if h.randf() > part:
			continue
		var o := Objet.new()
		o.genre = genre
		o.c = alv.points[i]
		o.u = o.c.cross(Vector3.UP if absf(o.c.y) < 0.9 else Vector3.RIGHT).normalized().rotated(o.c, h.randf() * TAU)
		o.v = o.c.cross(o.u)
		o.phases = Vector3(h.randf(), h.randf(), h.randf()) * TAU
		match genre:
			ILE:
				o.taille = espace * (0.13 + 0.24 * h.randf())
				o.fond = o.taille * h.randf_range(0.6, 0.95)
				o.alt = h.randf_range(16.0, 80.0) * taille * leger  # au-dessus du terrain, voir placer()
				o.anneaux = [0.0, 0.22, 0.44, 0.64, 0.82, 0.94, 1.0]
			ARCHE:
				o.taille = espace * h.randf_range(0.14, 0.27)
				o.fond = o.taille * h.randf_range(0.9, 1.5) * leger  # hauteur
				o.large = h.randf_range(3.5, 6.0) * taille
				o.m = 14
				o.n = 2
			GEODE:
				o.taille = espace * h.randf_range(0.09, 0.15)
				o.anneaux = [0.0, 0.25, 0.5, 0.7, 0.84, 0.94, 1.0]
				o.n = 14
				o.trou = h.randi_range(3, 5)
		objets[i] = o


## Avant le relief : choisit les places. zone : étrangeté permise ; base : relief ordinaire.
func placer(zone: Callable, base: Callable) -> void:
	for i in alv.n:
		var o := objets[i]
		if o == null:
			continue
		if zone.call(o.c) < 0.5:
			objets[i] = null
			continue
		nombre += 1
		var sol: float = base.call(o.c)
		if genre == ILE:
			var maxi := sol
			for k in 8:
				maxi = maxf(maxi, base.call(o.dir(Vector2.from_angle(k * TAU / 8.0) * o.taille * 0.85, rayon)))
			o.alt += maxi
			o.decale = o.alt - sol
		elif genre == GEODE:
			o.alt = sol + 13.0  # sur une butte, au-dessus des colonnes


## Place dans l'objet le plus proche : (distance au centre / distance au bord, rang) ou (9, -1).
func part_du_bord(d: Vector3) -> Vector2:
	var i := int(alv.proche(d).x)
	var o := objets[i]
	if o == null:
		return Vector2(9.0, -1.0)
	var p := o.plan(d, rayon)
	return Vector2(p.length() / o.bord(p.angle()), i)


## Après le relief : calcule les sommets.
func batir(relief: Relief) -> void:
	var bruit := FastNoiseLite.new()
	bruit.seed = relief.monde.graine & 0xffff
	bruit.frequency = 1.0 / 26.0
	for o in objets:
		if o == null:
			continue
		if o.genre == ARCHE:
			_arche(o, relief)
		else:
			_rond(o, relief, bruit)
		for p in o.haut:
			sommet = maxf(sommet, p.length() - rayon)


func _rond(o: Objet, relief: Relief, bruit: FastNoiseLite) -> void:
	for j in o.n:
		var a := j * TAU / o.n
		o.contour.append(Vector2.from_angle(a) * o.bord(a))
	var ici := relief.ordinaire(o.c)
	for i in o.m + 1:
		var t := o.anneaux[i]
		for j in o.n:
			var d := o.dir(o.contour[j] * t, rayon)
			var x := bruit.get_noise_3dv(d * rayon)
			if i == 0:
				x = bruit.get_noise_3dv(o.c * rayon)
			var h := 0.0
			var b := 0.0
			if o.genre == ILE:
				h = o.alt + clampf((relief.ordinaire(d) - ici) * 0.25, -5.0, 5.0) * (1.0 - t * t) + x * 1.2 - 2.0 * pow(t, 8.0)
				b = o.alt - 3.5 - o.fond * pow(1.0 - t, 0.8) * (0.8 + 0.7 * x)
				b = minf(b, h - 1.5)
			else:
				var r := o.taille * 0.85
				h = o.alt + r * sqrt(1.0 - t * t) * (1.0 + 0.10 * x) - (3.0 if i == o.m else 0.0)
				b = o.alt + r * 0.86 * sqrt(maxf(1.0 - pow(t / 0.9, 2.0), 0.0)) - (4.0 if t > 0.9 else 0.0)
			o.haut.append(d * (rayon + h))
			o.bas.append(d * (rayon + b))


func _arche(o: Objet, relief: Relief) -> void:
	# Le long du champ magnétique.
	var b := relief.anomalie.champ(o.c)
	b -= o.c * b.dot(o.c)
	if b.length() > 0.05:
		o.u = b.normalized()
		o.v = o.c.cross(o.u)
	var sa := relief.ordinaire_etrange(o.dir(Vector2(-o.taille, 0), rayon))
	var sb := relief.ordinaire_etrange(o.dir(Vector2(o.taille, 0), rayon))
	for i in o.m + 1:
		var s := i * 2.0 / o.m - 1.0
		var y := lerpf(sa, sb, (s + 1.0) * 0.5) - 6.0 + o.fond * (1.0 - s * s)
		for j in o.n + 1:
			var w := j * 2.0 / o.n - 1.0
			var d := o.dir(Vector2(s * o.taille, w * o.large), rayon)
			o.haut.append(d * (rayon + y + (1.2 if j == 1 else 0.0)))
			o.bas.append(d * (rayon + y - (4.0 + 5.0 * s * s) - (1.0 if j == 1 else 0.0)))


## Maille touchée : (anneau, secteur, moitié), anneau -1 s'il n'y a rien.
func _maille(o: Objet, d: Vector3) -> Vector3i:
	var rien := Vector3i(-1, 0, 0)
	if d.dot(o.c) < 0.5:
		return rien
	var p := o.plan(d, rayon)
	if o.genre == ARCHE:
		var x := (p.x / o.taille + 1.0) * 0.5 * o.m
		var z := (p.y / o.large + 1.0) * 0.5 * o.n
		if x < 0.0 or z < 0.0 or x >= o.m or z >= o.n:
			return rien
		return Vector3i(int(x), int(z), 0 if x - int(x) > z - int(z) else 1)
	var j := int(fposmod(p.angle(), TAU) / TAU * o.n) % o.n
	var a := o.contour[j]
	var b := o.contour[(j + 1) % o.n]
	var det := a.cross(b)
	var al := p.cross(b) / det
	var be := a.cross(p) / det
	var t := al + be
	if t >= 1.0:
		return rien
	var i := 0
	while t >= o.anneaux[i + 1]:
		i += 1
	if o.absente(i, j):
		return rien
	var t0 := o.anneaux[i]
	return Vector3i(i, j, 0 if -t0 * be - o.anneaux[i + 1] * (al - t0) < 0.0 else 1)


static func _rang(o: Objet, i: int, j: int) -> int:
	return i * (o.n + 1) + j if o.genre == ARCHE else i * o.n + j % o.n


func _percer(o: Objet, t: PackedVector3Array, k: Vector3i, d: Vector3) -> float:
	var a := t[_rang(o, k.x, k.y)]
	var c := t[_rang(o, k.x + 1, k.y + 1)]
	var b := t[_rang(o, k.x + 1, k.y)] if k.z == 0 else t[_rang(o, k.x, k.y + 1)]
	var n := (b - a).cross(c - a)
	var f := n.dot(d)
	return a.length() - rayon if absf(f) < 1.0e-6 else n.dot(a) / f - rayon


## (dessous, dessus) de ce qui se trouve dans la direction d ; dessus = -INF s'il n'y a rien.
func bornes(d: Vector3) -> Vector2:
	var o := objets[int(alv.proche(d).x)]
	if o != null:
		var k := _maille(o, d)
		if k.x >= 0:
			return Vector2(_percer(o, o.bas, k, d), _percer(o, o.haut, k, d))
	return Vector2(INF, -INF)


# --- Mailles affichées ---

## Tableaux de tous les objets d'un secteur du ciel, relatifs à « centre ».
func tableaux(relief: Relief, liste: Array, centre: Vector3) -> Tableaux:
	var t := Tableaux.new()
	t.centre = centre
	for o: Objet in liste:
		var tein := relief.teinte(o.c)
		for i in o.m:
			for j in o.n:
				if o.absente(i, j):
					continue
				var a := _rang(o, i, j)
				var b := _rang(o, i, j + 1)
				var c := _rang(o, i + 1, j)
				var d := _rang(o, i + 1, j + 1)
				var x := fposmod(sin(i * 12.99 + j * 78.2 + o.taille) * 437.5, 1.0)
				var dessus := Color(0, 0, 0)
				var dessous := Color(1, 0.15 + 0.5 * x, 0.55 * (1.0 - o.anneaux[i])) if o.genre != ARCHE else Color(1, 0.1, 0.3)
				if o.genre == ARCHE:
					dessus = Color(1, 0.15 + 0.25 * x, 0)
				elif o.genre == GEODE:
					dessus = Color(0.45, 0.1 * x, 0.25)
					dessous = Color(1, 0.45 + 0.55 * x, 0.0)
				for q: Array in [[a, c, d], [a, d, b]]:
					if i == 0 and o.genre != ARCHE and q[1] == d:
						continue
					_tri(t, o, tein, x, o.haut[q[0]], o.haut[q[1]], o.haut[q[2]], o.c, dessus)
					_tri(t, o, tein, x, o.bas[q[0]], o.bas[q[1]], o.bas[q[2]], -o.c, dessous)
				# Tranches : flancs des arches, bord des îles, cassure des géodes.
				if o.genre == ARCHE:
					if j == 0:
						_flanc(t, o, tein, x, a, c, -o.v, dessous)
					if j == o.n - 1:
						_flanc(t, o, tein, x, b, d, o.v, dessous)
				else:
					var dehors := (o.haut[c] + o.haut[d]) * 0.5 - o.haut[0]
					if i == o.m - 1 and o.genre == ILE:
						_flanc(t, o, tein, x, c, d, dehors, dessous)
					if o.genre == GEODE and i > 0:
						var tour := o.c.cross(dehors)
						if j == o.trou:
							_flanc(t, o, tein, x, a, c, tour, dessous)
							_flanc(t, o, tein, x, a, c, -tour, dessous)
						if j == o.n - 1:
							_flanc(t, o, tein, x, b, d, tour, dessous)
							_flanc(t, o, tein, x, b, d, -tour, dessous)
		if o.genre == GEODE:
			_cristaux(t, o, tein)
	return t


func _flanc(t: Tableaux, o: Objet, tein: float, x: float, a: int, b: int, vers: Vector3, col: Color) -> void:
	_tri(t, o, tein, x, o.haut[a], o.haut[b], o.bas[b], vers, col)
	_tri(t, o, tein, x, o.haut[a], o.bas[b], o.bas[a], vers, col)


func _tri(t: Tableaux, o: Objet, tein: float, x: float, a: Vector3, b: Vector3, c: Vector3, vers: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).dot(vers) < 0.0:
		var g := b
		b = c
		c = g
	for p: Vector3 in [a, b, c]:
		t.pts.append(p - t.centre)
		t.uv.append(Vector2(tein, x))
		t.col.append(col)
		# Voir relief.gdshader : au-delà de 1e6, l'écart d'altitude pour les couleurs.
		t.ecart.append_array([0.0, 0.0, 0.0, 1.0e6 + clampf(o.decale, 0.0, 900.0)])


## Pointes tapissant l'intérieur, tournées vers le centre.
func _cristaux(t: Tableaux, o: Objet, tein: float) -> void:
	var h := RandomNumberGenerator.new()
	h.seed = int(o.phases.x * 1.0e6)
	var coeur := o.c * (rayon + o.alt + o.taille * 0.45)
	for k in 34:
		var j := h.randi_range(o.trou, o.n - 1)
		var a := (j + h.randf()) * TAU / o.n
		var p := h.randf_range(0.15, 0.78)
		var d := o.dir(Vector2.from_angle(a) * o.bord(a) * p, rayon)
		var au_sol := k % 3 == 0 and p > 0.45
		var b := bornes(d).x if not au_sol else o.alt - 2.0
		var pied := d * (rayon + b)
		var axe := (coeur - pied).normalized()
		if au_sol:
			axe = (axe + d * 1.5).normalized()
		var l := o.taille * h.randf_range(0.10, 0.30)
		var w := axe.cross(o.u).normalized() * l * 0.17
		var bout := pied + axe * l
		var col := Color(1, h.randf_range(0.7, 1.0), 0)
		for q in 5:
			var r0 := w.rotated(axe, q * TAU / 5.0)
			var r1 := w.rotated(axe, (q + 1) * TAU / 5.0)
			_tri(t, o, tein, h.randf(), pied + r0 - axe, pied + r1 - axe, bout, r0 + r1, col)


## Objets groupés par région, pour ne dessiner que ce qui est en vue.
func groupes() -> Array:
	var g := {}
	for o in objets:
		if o != null:
			var k := Semis.cle(o.c)
			var r := Vector3i(k.x, k.y * 4 / Semis.COTE, k.z * 4 / Semis.COTE)
			if not g.has(r):
				g[r] = []
			g[r].append(o)
	return g.values()
