class_name Relief
extends RefCounted
## Forme de la planète, calculée à partir d'une graine. Aucun affichage ici.
## Lecture seule après _init : utilisable depuis plusieurs fils d'exécution.

const N := Reglages.CELLULES

## Faces du cube : [normale, axe a, axe b] avec a x b = normale.
const FACES: Array = [
	[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
	[Vector3.LEFT, Vector3.BACK, Vector3.UP],
	[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
	[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
	[Vector3.BACK, Vector3.RIGHT, Vector3.UP],
	[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
]

var monde: Monde
var climat: Climat
var rayon := 1500.0
var bas := -80.0  # bornes du relief, mesurées avec une marge
var haut := 280.0
var mer := -1.0e9  # niveau du liquide
var niveaux := Vector4.ZERO  # altitudes qui séparent creux, plaine, colline, roche et sommet
var _petit := 1.0  # réduit le relief des lunes
var _continent := FastNoiseLite.new()
var _masque := FastNoiseLite.new()
var _crete := FastNoiseLite.new()
var _colline := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _cellule := FastNoiseLite.new()  # cratères, aiguilles, failles
var _plaque := FastNoiseLite.new()  # hauteur propre à chaque plaque
var structures: Structures  # ce qui se dresse au-dessus du sol, ou null
var anomalie: Anomalie  # null sur une planète ordinaire


func _init(m: Monde) -> void:
	monde = m
	climat = Climat.new(m)
	rayon = m.rayon
	_petit = clampf(rayon / 1500.0, 0.3, 1.0)
	var graine := m.graine & 0xffffff
	var f := 1.0 / (m.echelle * _petit)
	_regler(_continent, graine, f / 1300.0, FastNoiseLite.FRACTAL_FBM, 2)
	_regler(_masque, graine + 1, f / 900.0, FastNoiseLite.FRACTAL_FBM, 2)
	_regler(_crete, graine + 2, f / 520.0, FastNoiseLite.FRACTAL_RIDGED, 4)
	_regler(_colline, graine + 3, f / 240.0, FastNoiseLite.FRACTAL_FBM, 3)
	_regler(_detail, graine + 4, 1.0 / 35.0, FastNoiseLite.FRACTAL_NONE, 1)
	for b: FastNoiseLite in [_cellule, _plaque]:
		_regler(b, graine + 5, f / 230.0, FastNoiseLite.FRACTAL_NONE, 1)
		b.noise_type = FastNoiseLite.TYPE_CELLULAR
		b.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	_cellule.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_plaque.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	if m.forme == Monde.FAILLES:
		_cellule.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	elif m.forme == Monde.AIGUILLES:
		_cellule.frequency = f / 150.0
		_plaque.frequency = f / 150.0
	if m.anomalie != Monde.AUCUNE:
		anomalie = Anomalie.new(m)
		anomalie.preparer(_ordinaire)
	# Mesure : niveau de la mer et bandes de couleur, quelle que soit la forme.
	var t := PackedFloat32Array()
	for i in 4000:
		var y := 1.0 - 2.0 * (i + 0.5) / 4000.0
		var a := i * 2.399963
		t.append(brut(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))))
	t.sort()
	if m.liquide != Monde.SEC:
		mer = t[int(m.part_mer * 4000.0)]
	bas = maxf(t[0], mer) - 25.0
	haut = t[-1] + (45.0 if anomalie == null else 130.0)
	if anomalie and anomalie.structures:
		structures = anomalie.structures
		structures.batir(self)
		haut = maxf(haut, structures.sommet + 20.0)
	var terre := t.slice(int(m.part_mer * 4000.0) if m.liquide != Monde.SEC else 0)
	var n := terre.size()
	niveaux = Vector4(terre[int(n * 0.10)], terre[int(n * 0.52)], terre[int(n * 0.80)], terre[int(n * 0.965)])


func _regler(b: FastNoiseLite, graine: int, freq: float, fractale: int, octaves: int) -> void:
	b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	b.seed = graine
	b.frequency = freq
	b.fractal_type = fractale as FastNoiseLite.FractalType
	b.fractal_octaves = octaves


## Altitude du sol ou du liquide (m) dans la direction unitaire d.
func hauteur(d: Vector3) -> float:
	return _surface(d, brut(d))


func _surface(d: Vector3, h: float) -> float:
	if h >= mer:
		return h
	return mer + (_detail.get_noise_3dv(d * rayon) * 0.15 if monde.liquide == Monde.BANQUISE else 0.0)


## Profondeur du liquide, 0 au sec. La banquise est solide.
func profondeur(d: Vector3) -> float:
	return 0.0 if monde.liquide == Monde.BANQUISE else maxf(mer - brut(d), 0.0)


## Profondeur du moment : la marée la réduit, le gel l'annule.
func fond_vivant(d: Vector3) -> float:
	if mer < -1.0e8:
		return 0.0
	var f := profondeur(d) - climat.baisse(d)
	return maxf(f, 0.0) if f > 0.0 and climat.solide(d) < 0.5 else 0.0


## Relief sans la mer.
func brut(d: Vector3) -> float:
	return _tout(d).x


## (relief sans la mer, étrangeté, motif, creux) : voir Anomalie.
func _tout(d: Vector3) -> Vector4:
	var t := Vector4(_ordinaire(d), 0, 0, 0) if anomalie == null else anomalie.calculer(d, _ordinaire(d))
	t.x += _detail.get_noise_3dv(d * rayon) * 0.8
	return t


## 0 sur un sol ordinaire, 1 en pleine anomalie.
func etrangete(d: Vector3) -> float:
	return 0.0 if anomalie == null else _tout(d).y


func ordinaire(d: Vector3) -> float:
	return _ordinaire(d)


## Relief étrange, sans la mer ni le grain.
func ordinaire_etrange(d: Vector3) -> float:
	return anomalie.calculer(d, _ordinaire(d)).x


## Matière du sol au point p, ou -1 dans un liquide. Mêmes règles que relief.gdshader.
func matiere(p: Vector3) -> int:
	var d := p.normalized()
	if perche(p):
		return [Matiere.LEGERE, Matiere.MAGNETITE, Matiere.LUMIERE][structures.genre]
	var h := hauteur(d)
	if mer > -1.0e8 and h <= mer + 0.02:
		if fond_vivant(d) > 0.0:
			return -1
		if monde.liquide == Monde.BANQUISE or climat.solide(d) > 0.5:
			return Matiere.BASALTE if monde.liquide == Monde.LAVE else Matiere.GLACE
	if anomalie and monde.anomalie in Monde.PIERRES and etrangete(d) > 0.55:
		return Monde.PIERRES[monde.anomalie]
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * (2.0 / rayon)
	var pente := Vector2(hauteur((d + a).normalized()) - h, hauteur((d + d.cross(a)).normalized()) - h).length() * 0.5
	var plat := 1.0 / sqrt(1.0 + pente * pente)
	var t := teinte(d)
	if plat < 0.78:
		return monde.matieres[Matiere.PAROI]
	if monde.givre and climat.moyenne(d) - maxf(h, 0.0) * monde.t_altitude + (t - 0.5) * 9.0 < -7.0:
		return Matiere.NEIGE
	var n := h + (t - 0.5) * 0.35 * (niveaux.z - niveaux.x)
	if n < niveaux.x:
		return monde.matieres[Matiere.CREUX]
	if n < niveaux.y:
		return monde.matieres[Matiere.HUMIDE if t < 0.5 else Matiere.SECHE]
	if n < niveaux.z:
		return monde.matieres[Matiere.COLLINE]
	return monde.matieres[Matiere.PAROI if n < niveaux.w else Matiere.SOMMET]


# --- Ce qui porte et ce qui bloque, au point p (coordonnées de planète) ---

## Altitude de la surface qui porte p : le sol, ou le dessus d'une structure si p est plutôt au-dessus.
func sous(p: Vector3) -> float:
	var d := p.normalized()
	var g := hauteur_sol(d)
	if structures:
		var b := structures.bornes(d)
		if b.y > g and p.length() - rayon >= (maxf(b.x, g) + b.y) * 0.5:
			return b.y
	return g


## Vrai si ce qui porte p est une structure et non le sol.
func perche(p: Vector3) -> bool:
	if structures == null:
		return false
	var d := p.normalized()
	var b := structures.bornes(d)
	return b.y > hauteur(d) and p.length() - rayon >= (b.x + b.y) * 0.5


## Point le plus haut, sol et structures confondus.
func sommet(d: Vector3) -> float:
	var g := hauteur_sol(d)
	return g if structures == null else maxf(g, structures.bornes(d).y)


## Vrai si p est dans la matière d'une structure, à « marge » près.
func dans(p: Vector3, marge: float) -> bool:
	if structures == null:
		return false
	var b := structures.bornes(p.normalized())
	var a := p.length() - rayon
	return a > b.x - marge and a < b.y + marge


## Vrai si un corps de « taille » mètres, pieds en p, est arrêté par une structure (mur ou plafond).
func bloque(p: Vector3, taille_corps: float, marche_max: float) -> bool:
	if structures == null:
		return false
	var b := structures.bornes(p.normalized())
	var a := p.length() - rayon
	return a + taille_corps > b.x and a < b.y - marche_max


func fond_ici(p: Vector3) -> float:
	return 0.0 if perche(p) else fond_vivant(p.normalized())


func _ordinaire(d: Vector3) -> float:
	var p := d * rayon
	var amp := monde.amplitude
	var c := _continent.get_noise_3dv(p)
	var o := _colline.get_noise_3dv(p)
	var m := smoothstep(0.02, 0.42, _masque.get_noise_3dv(p))
	var h := c * 45.0
	match monde.forme:
		Monde.COLLINES:
			h += o * 34.0 * amp * smoothstep(-0.15, 0.35, c)
		Monde.PICS:
			h += o * 20.0 * amp
			var k := _crete.get_noise_3dv(p) * 0.5 + 0.5
			h += (0.25 + 0.75 * m) * k * k * k * 300.0 * amp
		Monde.MESAS:
			if m > 0.0:
				var t := (m * 105.0 + _crete.get_noise_3dv(p) * 26.0) * amp / 30.0
				var e := floorf(t)
				h += (e + smoothstep(0.55, 1.0, t - e)) * 30.0
		Monde.CRATERES:
			var v := _cellule.get_noise_3dv(p) + 1.0
			var force := 0.45 + 0.55 * absf(_plaque.get_noise_3dv(p))
			h += o * 16.0 * amp + (smoothstep(0.0, 0.34, v) - 1.0) * 42.0 * amp * force
			var b := (v - 0.40) / 0.08
			h += exp(-b * b) * 15.0 * amp * force
		Monde.DUNES:
			# Longues vagues de sable, toutes orientées dans le même sens.
			var v := 1.0 - absf(_colline.get_noise_3d(p.x * 1.2, p.y * 0.4, p.z * 1.2))
			h = c * 30.0 + v * v * 27.0 * amp
		Monde.CANYONS:
			var v := absf(_masque.get_noise_3dv(p * 1.7))
			h = c * 26.0 + o * 9.0 + 38.0 - (1.0 - smoothstep(0.025, 0.11, v)) * 88.0 * amp
			h -= (1.0 - smoothstep(0.10, 0.17, v)) * 16.0
		Monde.TERRASSES:
			var t := (c * 62.0 + o * 42.0 * amp) / 13.0
			var e := floorf(t)
			h = (e + smoothstep(0.62, 1.0, t - e)) * 13.0
		Monde.AIGUILLES:
			var v := _cellule.get_noise_3dv(p) + 1.0
			var x := _plaque.get_noise_3dv(p)
			h += o * 14.0 + smoothstep(0.42, 0.20, v) * maxf(x + 0.35, 0.0) * 105.0 * amp
		Monde.FAILLES:
			var v := _cellule.get_noise_3dv(p) + 1.0
			var x := _plaque.get_noise_3dv(p)
			h = c * 34.0 + o * 8.0 + smoothstep(0.02, 0.15, v) * (34.0 + x * 26.0 * amp)
		Monde.VALLEES:
			var k := _crete.get_noise_3dv(p * 0.7) * 0.5 + 0.5
			h += (k * k * 95.0 - 30.0) * amp + o * 10.0
	if monde.monts > 0.0 and m > 0.0 and monde.forme != Monde.PICS:
		var k := _crete.get_noise_3dv(p) * 0.5 + 0.5
		h += m * k * k * 210.0 * monde.monts
	return h * _petit


## Terrain sec et plat le plus proche de d, en cherchant en spirale.
func zone_plate(d: Vector3) -> Vector3:
	d = d.normalized()
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := d.cross(a)
	var secours := d
	var trouve := false
	for i in 2500:
		var e := (a * cos(i * 2.399963) + b * sin(i * 2.399963)) * sqrt(i) * 0.024
		var p := (d + e).normalized()
		var h := hauteur(p)
		if h < mer + 1.5 or h > niveaux.z + 4.0:
			continue
		if not trouve:
			trouve = true
			secours = p
		var plat := true
		for k in 8:
			var q := (p + (a * cos(k * PI / 4) + b * sin(k * PI / 4)) * (14.0 / rayon)).normalized()
			if absf(hauteur(q) - h) > 1.7 or (structures and structures.bornes(q).y > h):
				plat = false
				break
		if plat:
			return p
	return secours


## Sécheresse, entre 0 (humide) et 1 : l'air lâche sa pluie sur le versant au vent.
func teinte(d: Vector3) -> float:
	var p := d * rayon
	var n := _colline.get_noise_3dv(p * 0.6 + Vector3(900, 0, 0)) * 0.9 + 0.5
	if monde.pression <= 0.0 or monde.eau < 0.1:
		return clampf(n, 0.0, 1.0)
	var amont := smoothstep(0.02, 0.42, _masque.get_noise_3dv(p - climat.vent(d) * 260.0 * _petit))
	var ici := smoothstep(0.02, 0.42, _masque.get_noise_3dv(p))
	return clampf(n * 0.6 + 0.42 - monde.eau * 0.4 + 0.55 * amont - 0.40 * ici, 0.0, 1.0)


## Partage le décor en zones, de part et d'autre de zéro.
func bosquet(d: Vector3) -> float:
	return _colline.get_noise_3dv(d * rayon * 0.5 + Vector3(0, 700, 0))


## Direction unitaire du point (u, v) de la face, u et v entre -1 et 1.
static func direction(face: int, u: float, v: float) -> Vector3:
	var f: Array = FACES[face]
	return (f[0] + f[1] * tan(u * PI * 0.25) + f[2] * tan(v * PI * 0.25)).normalized()


func _point(face: int, i: int, j: int, vif: bool) -> Vector3:
	var g := float(N << Reglages.NIVEAU_MAX)
	var d := direction(face, i / g * 2.0 - 1.0, j / g * 2.0 - 1.0)
	var h := hauteur(d)
	if vif and h <= mer:
		h -= minf(profondeur(d), climat.baisse(d))
	return d * (rayon + h)


## Altitude exacte du sol affiché (mailles les plus fines) dans la direction d.
## vif : avec la marée du moment, donc seulement dans le fil principal.
func hauteur_sol(d: Vector3, vif := true) -> float:
	vif = vif and monde.marees > 0.0
	var face := 0
	var mieux := -2.0
	for k in 6:
		var s: float = d.dot(FACES[k][0])
		if s > mieux:
			mieux = s
			face = k
	var g := N << Reglages.NIVEAU_MAX
	var gu := (atan(d.dot(FACES[face][1]) / mieux) * 4.0 / PI + 1.0) * 0.5 * g
	var gv := (atan(d.dot(FACES[face][2]) / mieux) * 4.0 / PI + 1.0) * 0.5 * g
	var i := clampi(int(gu), 0, g - 1)
	var j := clampi(int(gv), 0, g - 1)
	var a := _point(face, i, j, vif)
	var b := _point(face, i + 1, j + 1, vif)
	var c := _point(face, i + 1, j, vif) if gu - i > gv - j else _point(face, i, j + 1, vif)
	var n := (b - a).cross(c - a)
	return n.dot(a) / n.dot(d) - rayon


## Tableaux d'un morceau de relief. Appelé hors du fil principal.
## Chaque sommet connaît aussi sa place dans le morceau parent (CUSTOM0) :
## le shader glisse de l'une à l'autre, donc pas de saut de détail ni de trou.
func morceau(face: int, niveau: int, x: int, y: int) -> Dictionary:
	var pas := 2.0 / float(N << niveau)
	var centre := direction(face, (x * N + N * 0.5) * pas - 1.0, (y * N + N * 0.5) * pas - 1.0) * rayon
	var cote := N + 1
	var pts := PackedVector3Array()
	pts.resize(cote * cote)
	var uv := PackedVector2Array()
	uv.resize(cote * cote)
	var fond := PackedVector2Array()  # profondeur du liquide
	fond.resize(cote * cote)
	var signe := PackedColorArray()  # étrangeté, motif, creux
	signe.resize(cote * cote)
	for j in cote:
		for i in cote:
			var d := direction(face, (x * N + i) * pas - 1.0, (y * N + j) * pas - 1.0)
			var t := _tout(d)
			pts[j * cote + i] = d * (rayon + _surface(d, t.x)) - centre
			fond[j * cote + i] = Vector2(maxf(mer - t.x, 0.0) if mer > -1.0e8 and monde.liquide != Monde.BANQUISE else 0.0, 0.0)
			signe[j * cote + i] = Color(t.y, t.z, t.w)
			uv[j * cote + i] = Vector2(teinte(d), fposmod(sin(i * 12.99 + j * 78.23 + x * 3.7 + y * 9.1) * 437.5, 1.0))
	var portee := 1.0e9
	if niveau > 0:
		portee = Reglages.PORTEE * taille(niveau - 1)
	var ecart := PackedFloat32Array()
	ecart.resize(cote * cote * 4)
	for j in cote:
		for i in cote:
			var k := j * cote + i
			var di := i & 1
			var dj := j & 1
			var e := Vector3.ZERO
			fond[k].y = fond[k].x
			if di | dj:
				fond[k].y = (fond[k - di - dj * cote].x + fond[k + di + dj * cote].x) * 0.5
				e = (pts[k - di - dj * cote] + pts[k + di + dj * cote]) * 0.5 - pts[k]
			ecart[k * 4] = e.x
			ecart[k * 4 + 1] = e.y
			ecart[k * 4 + 2] = e.z
			ecart[k * 4 + 3] = portee
	# Jupe : bord redoublé vers le bas, cache un éventuel jour pendant un chargement.
	var bas := -centre.normalized() * (taille(niveau) * 0.03)
	for k in bord():
		pts.append(pts[k] + bas)
		uv.append(uv[k])
		fond.append(fond[k])
		signe.append(signe[k])
		for q in 4:
			ecart.append(ecart[k * 4 + q])
	return {"pts": pts, "uv": uv, "fond": fond, "ecart": ecart, "signe": signe, "centre": centre}


func taille(niveau: int) -> float:
	return rayon * PI * 0.5 / float(1 << niveau)


## Indices des sommets du bord, dans l'ordre du tour.
static func bord() -> PackedInt32Array:
	var c := N + 1
	var t := PackedInt32Array()
	for i in N:
		t.append(i)
	for j in N:
		t.append(j * c + N)
	for i in N:
		t.append(N * c + N - i)
	for j in N:
		t.append((N - j) * c)
	return t


## Triangles, identiques pour tous les morceaux.
static func indices() -> PackedInt32Array:
	var c := N + 1
	var t := PackedInt32Array()
	for j in N:
		for i in N:
			var k := j * c + i
			t.append_array([k, k + c + 1, k + 1, k, k + c, k + c + 1])
	var b := bord()
	var m := b.size()
	for q in m:
		var a0 := b[q]
		var a1 := b[(q + 1) % m]
		var b0 := c * c + q
		var b1 := c * c + (q + 1) % m
		t.append_array([a0, a1, b0, a1, b1, b0])
	return t
