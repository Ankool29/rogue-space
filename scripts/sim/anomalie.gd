class_name Anomalie
extends RefCounted
## Ce que l'anomalie d'une planète fait à son relief. Lois et sources : docs/ETAPE6.md. Lecture seule après preparer().

var monde: Monde
var _rayon := 1500.0
var _k := 1.0  # taille des motifs, réduite sur les lunes
var _leger := 1.0  # hauteur permise par la pesanteur
var _tache := FastNoiseLite.new()  # étendue des zones étranges
var _pli := FastNoiseLite.new()
var _alv: Alveoles
var _e1 := Vector3.RIGHT  # repère du champ magnétique
var _e2 := Vector3.BACK
var _cretes := 60.0
var _pans := 5  # fractale : nombre de côtés
var _part := 0.382  # fractale : taille d'une copie
var _creuse := true  # fractale : pas de copie au centre
var _sens := 1.0  # fractale : montagnes ou gouffres
var _facettes := false
var structures: Structures  # îles, arches, géodes ; null si l'anomalie n'en a pas
var _tetes := PackedFloat32Array()  # cristal : hauteur de chaque colonne


func _init(m: Monde) -> void:
	monde = m
	_rayon = m.rayon
	_k = lerpf(0.5, 1.0, clampf(_rayon / 1500.0, 0.0, 1.0))
	_leger = clampf(pow(Reglages.GRAVITE / m.gravite, 0.6), 0.7, 1.7)
	var h := RandomNumberGenerator.new()
	h.seed = m.graine ^ 0x5eed
	var g := m.graine & 0xffffff
	for b: FastNoiseLite in [_tache, _pli]:
		b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		b.fractal_type = FastNoiseLite.FRACTAL_NONE
	_tache.seed = g + 11
	_tache.frequency = 1.0 / (620.0 * _k)
	_pli.seed = g + 12
	_pli.frequency = 1.0 / (h.randf_range(80.0, 150.0) * _k)
	var espace := 100.0
	match m.anomalie:
		Monde.MAGNETIQUE:
			espace = h.randf_range(44.0, 66.0) * _k
			_e1 = m.champ.cross(Vector3.RIGHT if absf(m.champ.x) < 0.8 else Vector3.UP).normalized()
			_e2 = m.champ.cross(_e1)
			_cretes = roundf(TAU * _rayon / (h.randf_range(80.0, 130.0) * _k))
		Monde.CRISTALLINE:
			# Refroidissement lent (grosse planète, peu de volcans) : colonnes larges.
			espace = clampf(30.0 + 34.0 * _rayon / 1500.0 * (1.2 - monde.volcan), 36.0, 84.0) * lerpf(0.8, 1.0, _k)
			_facettes = h.randf() < 0.4
		Monde.FRACTALE:
			espace = h.randf_range(560.0, 820.0) * _k
			_pans = [3, 4, 5, 6][h.randi() % 4]
			_part = {3: 0.5, 4: 0.3333, 5: 0.382, 6: 0.3333}[_pans]
			_creuse = _pans == 3 or h.randf() < 0.65
			_sens = -0.8 if h.randf() < 0.22 and m.liquide == Monde.SEC else 1.0
		Monde.VIVANTE:
			espace = h.randf_range(110.0, 170.0) * _k
	if m.anomalie in [Monde.INVERSEE, Monde.MAGNETIQUE, Monde.CRISTALLINE]:
		structures = Structures.new(m, _k, _leger)
	_alv = Alveoles.new(_rayon, espace, m.graine)


## Colonnes de cristal : chacune prend la hauteur du terrain en son centre. base : relief ordinaire.
func preparer(base: Callable) -> void:
	if structures:
		structures.placer(_place, base)
	if monde.anomalie != Monde.CRISTALLINE:
		return
	_tetes.resize(_alv.n)
	for i in _alv.n:
		var c := _alv.points[i]
		if _etendue(c) < 0.5:
			_tetes[i] = INF
			continue
		var h: float = base.call(c)
		_tetes[i] = floorf(h / 5.0) * 5.0 + _alv.hasard[i] * 13.0 * _k


## Où les structures peuvent se dresser.
func _place(d: Vector3) -> float:
	if monde.anomalie != Monde.MAGNETIQUE:
		return _etendue(d)
	var s := absf(d.dot(monde.champ))  # arches à la lisière des pôles, là où le champ s'incline
	return 1.0 if s > [0.80, 0.55, 0.30][monde.force] and s < [0.93, 0.85, 0.75][monde.force] else 0.0


## Zone couverte selon la force : traces, marquée, totale.
func _etendue(d: Vector3) -> float:
	if monde.force == 2:
		return 1.0
	var s := 0.34 if monde.force == 0 else -0.02
	return smoothstep(s, s + 0.10, _tache.get_noise_3dv(d * _rayon))


## Direction du champ magnétique (dipôle), en coordonnées de planète.
func champ(d: Vector3) -> Vector3:
	return (d * (3.0 * monde.champ.dot(d)) - monde.champ).normalized()


## h : relief ordinaire. Renvoie (relief, étrangeté du sol, motif, creux du motif).
func calculer(d: Vector3, h: float) -> Vector4:
	match monde.anomalie:
		Monde.MAGNETIQUE:
			return _magnetique(d, h)
		Monde.CRISTALLINE:
			return _cristalline(d, h)
		Monde.FRACTALE:
			return _fractale(d, h)
		Monde.VIVANTE:
			return _vivante(d, h)
		Monde.INVERSEE:
			return _inversee(d, h)
	return Vector4(h, 0, 0, 0)


## Aux pôles le champ sort du sol et le hérisse ; ailleurs il court à plat et trace des crêtes.
func _magnetique(d: Vector3, h: float) -> Vector4:
	var s := absf(d.dot(monde.champ))
	var seuil: float = [0.88, 0.74, 0.58][monde.force]
	var pole := smoothstep(seuil, seuil + 0.07, s)
	var bruit := _tache.get_noise_3dv(d * _rayon)
	var bande: float = smoothstep(seuil + 0.02, seuil - 0.10, s) * [0.0, 0.75, 1.0][monde.force]
	if monde.force == 2:
		h *= 0.4  # le champ a tout aplani, sauf ce qu'il dresse
	var zone := pole
	var motif := 0.0
	if pole > 0.0:
		var a := _alv.proche(d)
		var r := a.y / (a.y + a.z)  # 0 au centre, 1 au bord
		var pointe := pow(1.0 - r, 1.45) * (0.55 + 0.45 * _alv.hasard[int(a.x)])
		h = lerpf(h, h * 0.4, pole) + pointe * 92.0 * _k * _leger * pole
		motif = pointe
	if bande > 0.0:
		bande *= smoothstep(-0.25, 0.30, bruit)
		var phi := atan2(d.dot(_e2), d.dot(_e1))
		var v := absf(sin((phi * _cretes + 5.0 * bruit) * 0.5))
		var crete := (1.0 - v) * (1.0 - v)
		h += crete * 46.0 * _k * _leger * bande
		zone = maxf(zone, bande * smoothstep(0.0, 0.35, crete))
		motif = maxf(motif, crete * bande)
	if monde.force == 2:
		zone = maxf(zone, 0.55)
	return Vector4(h, zone, motif, 0.0)


func _cristalline(d: Vector3, h: float) -> Vector4:
	# Autour d'une géode, le sol est lisse et creusé en cuvette.
	var g := structures.part_du_bord(d)
	if g.x < 1.45:
		var sol: float = structures.objets[int(g.y)].alt - 2.5 * maxf(1.0 - g.x * g.x, 0.0)
		var autour := _colonnes(d, h) if g.x > 1.1 else Vector4(h, 1, 0, 0)
		var x := smoothstep(1.1, 1.45, g.x)
		return Vector4(lerpf(sol, autour.x, x), lerpf(0.6, autour.y, x), 0.35 * (1.0 - x) + autour.z * x, autour.w * x)
	return _colonnes(d, h)


func _colonnes(d: Vector3, h: float) -> Vector4:
	var a := _alv.proche(d)
	var i := int(a.x)
	var t := _tetes[i]
	if t == INF:
		return Vector4(h, 0, 0, 0)
	var x := _alv.hasard[i]
	var joint := 1.0 - smoothstep(0.0, 3.5, a.z)
	if _facettes:
		var c := _alv.points[i]
		var pente := Vector3(sin(x * 91.0), sin(x * 57.0), sin(x * 33.0)) * 0.42
		t += (d - c).dot(pente) * _rayon
	# Quelques colonnes ont poussé en géantes.
	var rare := fposmod(x * 37.7, 1.0)
	if rare < 0.05:
		t += minf(a.z * 5.5, (55.0 + 900.0 * rare) * _k * _leger)
		x = 1.0
	return Vector4(t - joint * 1.5, 1.0, x, joint)


## Montagne à pans qui porte ses propres copies, quatre tailles de suite.
func _fractale(d: Vector3, h: float) -> Vector4:
	var fond := 0.45 if monde.force == 2 else 0.0
	if monde.force == 2:
		h *= 0.5
	var a := _alv.proche(d)
	var x := _alv.hasard[int(a.x)]
	if x > [0.22, 0.6, 0.95][monde.force]:
		return Vector4(h, fond, 0, 0)
	var taille := (0.62 + 0.38 * fposmod(x * 23.0, 1.0)) * sqrt(4.0 * PI * _rayon * _rayon / _alv.n) * 0.54
	if a.y > taille:
		return Vector4(h, fond, 0, 0)
	h *= 1.0 - 0.8 * (1.0 - smoothstep(0.75, 1.0, a.y / taille))
	var c := _alv.points[int(a.x)]
	var u1 := c.cross(Vector3.UP if absf(c.y) < 0.9 else Vector3.RIGHT).normalized()
	var ecart := (d - c) * (_rayon / taille)
	var u := Vector2(ecart.dot(u1), ecart.dot(c.cross(u1))).rotated(x * 40.0)
	var angle := TAU / _pans
	var haut := taille * 0.46 * _leger
	var total := 0.0
	var motif := 0.0
	var zone := 0.0
	for niveau in 4:
		var l := u.length()
		var an := u.angle()
		var rho := l * cos(fposmod(an, angle) - angle * 0.5) / cos(angle * 0.5)
		if rho >= 1.0:
			break
		var t := minf((1.0 - rho) / 0.42, 1.0)
		if niveau == 0:
			zone = minf(t * 5.0, 1.0)
		total += haut * t
		motif = t * 0.45 + niveau * 0.18  # chaque copie se détache
		# Copie la plus proche : au centre ou sur un des coins.
		var coin := Vector2.ZERO
		if l > (1.0 - _part) * 0.5 or _creuse:
			coin = Vector2.from_angle(roundf(an / angle) * angle) * (1.0 - _part)
		u = (u - coin) / _part
		haut *= _part
	return Vector4(h + total * _sens, maxf(zone, fond), motif, 0.0)


## Peau de la roche : bourrelets, plis, cicatrices et pores.
func _vivante(d: Vector3, h: float) -> Vector4:
	var z := _etendue(d)
	if z <= 0.0:
		return Vector4(h, 0, 0, 0)
	var p := d * _rayon
	var lent := _tache.get_noise_3dv(p * 1.6 + Vector3(300, 0, 0))
	var v := absf(_pli.get_noise_3dv(p + Vector3(lent, -lent, lent) * 40.0 * _k))
	var w := minf(v * 2.1, 1.0)
	var bosse := w * (1.9 - 0.9 * w)  # dos rond, creux serré
	var ampleur := lerpf(0.4, 1.0, smoothstep(-0.45, 0.25, lent))  # des plis plus bas servent de passages
	var creux := 1.0 - smoothstep(0.15, 0.5, bosse)
	var t := h * 0.75 + (bosse * 23.0 - 9.0) * ampleur * _k * _leger
	var motif := bosse * 0.6
	var cicatrice := absf(lent - 0.12)
	if cicatrice < 0.05:
		var r := cicatrice / 0.05
		t += (4.0 * exp(-pow((r - 0.55) / 0.2, 2.0)) - 5.0 * (1.0 - smoothstep(0.0, 0.45, r))) * _k
		creux = maxf(creux, 1.0 - smoothstep(0.1, 0.5, r))
	var a := _alv.proche(d)
	var x := _alv.hasard[int(a.x)]
	if x < 0.45:
		var large := (16.0 + 52.0 * x) * _k
		var r := a.y / large  # parois assez douces pour en ressortir à pied
		if r < 1.8:
			t += large * (0.16 * exp(-pow((r - 1.1) / 0.32, 2.0)) - 0.34 * (1.0 - smoothstep(0.15, 0.95, r)))
			creux = maxf(creux, 1.0 - smoothstep(0.5, 0.9, r))
			motif = maxf(motif, exp(-pow((r - 1.05) / 0.3, 2.0)))
	return Vector4(lerpf(h, t, z), z, motif, creux * z)


## Sous chaque île, le vide qu'elle a laissé, à sa forme.
func _inversee(d: Vector3, h: float) -> Vector4:
	var z := _etendue(d) * 0.35
	var g := structures.part_du_bord(d)
	if g.x > 1.25:
		return Vector4(h, z, 0.0, 0.0)
	var o := structures.objets[int(g.y)]
	var levre := exp(-pow((g.x - 1.02) / 0.10, 2.0)) * 3.5 * _k
	var creux := pow(maxf(1.0 - g.x, 0.0), 0.8)
	var pli := 0.8 + 0.7 * _pli.get_noise_3dv(d * _rayon)
	return Vector4(h + levre - o.fond * 0.55 * creux * pli, maxf(z, 1.0 - smoothstep(0.96, 1.12, g.x)), 0.25 + 0.3 * pli, 0.75 * creux)
