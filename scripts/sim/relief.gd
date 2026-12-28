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
var rayon := 1500.0
var bas := -80.0  # bornes du relief, mesurées avec une marge
var haut := 280.0
var _continent := FastNoiseLite.new()
var _masque := FastNoiseLite.new()
var _crete := FastNoiseLite.new()
var _colline := FastNoiseLite.new()
var _detail := FastNoiseLite.new()


func _init(m: Monde) -> void:
	monde = m
	rayon = m.rayon
	var graine := m.graine & 0xffffff
	_regler(_continent, graine, 1.0 / 1300.0, FastNoiseLite.FRACTAL_FBM, 2)
	_regler(_masque, graine + 1, 1.0 / 900.0, FastNoiseLite.FRACTAL_FBM, 2)
	_regler(_crete, graine + 2, 1.0 / 520.0, FastNoiseLite.FRACTAL_RIDGED, 4)
	_regler(_colline, graine + 3, 1.0 / 240.0, FastNoiseLite.FRACTAL_FBM, 3)
	_regler(_detail, graine + 4, 1.0 / 35.0, FastNoiseLite.FRACTAL_NONE, 1)
	if m.type == Monde.DESERTIQUE:
		_detail.frequency = 1.0 / 80.0
	elif m.type == Monde.TOXIQUE:
		_detail.noise_type = FastNoiseLite.TYPE_CELLULAR
		_detail.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		_detail.frequency = 1.0 / 230.0
	bas = INF
	haut = -INF
	for i in 4000:
		var y := 1.0 - 2.0 * (i + 0.5) / 4000.0
		var a := i * 2.399963
		var h := hauteur(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
		bas = minf(bas, h)
		haut = maxf(haut, h)
	bas -= 25.0
	haut += 45.0


func _regler(b: FastNoiseLite, graine: int, freq: float, fractale: int, octaves: int) -> void:
	b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	b.seed = graine
	b.frequency = freq
	b.fractal_type = fractale as FastNoiseLite.FractalType
	b.fractal_octaves = octaves


## Altitude du relief (m) dans la direction unitaire d.
func hauteur(d: Vector3) -> float:
	var p := d * rayon
	var amp := monde.amplitude
	var c := _continent.get_noise_3dv(p)
	var m := smoothstep(0.02, 0.42, _masque.get_noise_3dv(p))
	match monde.type:
		Monde.GLACEE:
			# Banquise plate, pics acérés.
			var g := c * 60.0 + _colline.get_noise_3dv(p) * 22.0 * amp
			if m > 0.0:
				var k := _crete.get_noise_3dv(p) * 0.5 + 0.5
				g += m * k * k * k * 330.0 * amp
			var l := _detail.get_noise_3dv(p)
			return maxf(g + l * 0.9, -4.0 + l * 0.15)
		Monde.DESERTIQUE:
			# Dunes et plateaux en marches.
			var o := 1.0 - absf(_detail.get_noise_3dv(p))
			var g := c * 34.0 + o * o * 9.0 * (1.0 - m)
			if m > 0.0:
				var t := (m * 105.0 + _crete.get_noise_3dv(p) * 26.0) * amp / 30.0
				var e := floorf(t)
				g += (e + smoothstep(0.55, 1.0, t - e)) * 30.0
			return g
		Monde.TOXIQUE:
			# Collines molles et cratères.
			var g := c * 42.0 + _colline.get_noise_3dv(p) * 30.0 * amp
			var v := _detail.get_noise_3dv(p) + 1.0
			g += (smoothstep(0.0, 0.34, v) - 1.0) * 34.0 * amp
			var b := (v - 0.40) / 0.08
			return g + exp(-b * b) * 13.0 * amp
	var h := c * 45.0 + _detail.get_noise_3dv(p) * 0.9
	h += _colline.get_noise_3dv(p) * 34.0 * amp * smoothstep(-0.15, 0.35, c)
	if m > 0.0:
		var k := _crete.get_noise_3dv(p) * 0.5 + 0.5
		h += m * k * k * 230.0 * amp
	return h


## Terrain plat et bas le plus proche de d, en cherchant en spirale.
func zone_plate(d: Vector3) -> Vector3:
	d = d.normalized()
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := d.cross(a)
	for i in 1500:
		var e := (a * cos(i * 2.399963) + b * sin(i * 2.399963)) * sqrt(i) * 0.02
		var p := (d + e).normalized()
		var h := hauteur(p)
		if h < -8.0 or h > 14.0:
			continue
		var plat := true
		for k in 8:
			var q := (p + (a * cos(k * PI / 4) + b * sin(k * PI / 4)) * (25.0 / rayon)).normalized()
			if absf(hauteur(q) - h) > 2.0:
				plat = false
				break
		if plat:
			return p
	return d


## Variation de couleur lente, entre 0 et 1.
func teinte(d: Vector3) -> float:
	return clampf(_colline.get_noise_3dv(d * rayon * 0.6 + Vector3(900, 0, 0)) * 0.9 + 0.5, 0.0, 1.0)


## Direction unitaire du point (u, v) de la face, u et v entre -1 et 1.
static func direction(face: int, u: float, v: float) -> Vector3:
	var f: Array = FACES[face]
	return (f[0] + f[1] * tan(u * PI * 0.25) + f[2] * tan(v * PI * 0.25)).normalized()


func _point(face: int, i: int, j: int) -> Vector3:
	var g := float(N << Reglages.NIVEAU_MAX)
	var d := direction(face, i / g * 2.0 - 1.0, j / g * 2.0 - 1.0)
	return d * (rayon + hauteur(d))


## Altitude exacte du sol affiché (mailles les plus fines) dans la direction d.
func hauteur_sol(d: Vector3) -> float:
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
	var a := _point(face, i, j)
	var b := _point(face, i + 1, j + 1)
	var c := _point(face, i + 1, j) if gu - i > gv - j else _point(face, i, j + 1)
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
	for j in cote:
		for i in cote:
			var d := direction(face, (x * N + i) * pas - 1.0, (y * N + j) * pas - 1.0)
			pts[j * cote + i] = d * (rayon + hauteur(d)) - centre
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
			if di | dj:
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
		for q in 4:
			ecart.append(ecart[k * 4 + q])
	return {"pts": pts, "uv": uv, "ecart": ecart, "centre": centre}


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
