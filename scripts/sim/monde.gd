class_name Monde
extends RefCounted
## Fiche d'une planète. Le type fixe le climat et le danger ; tout le reste (relief,
## couleurs, ciel, mers, végétation, anneaux) est tiré séparément, d'où la variété.

enum { TEMPEREE, GLACEE, DESERTIQUE, TOXIQUE, OCEANIQUE, VOLCANIQUE, MORTE, CRISTALLINE, LUXURIANTE }
enum { COLLINES, PICS, MESAS, CRATERES, DUNES, CANYONS, TERRASSES, AIGUILLES, FAILLES, VALLEES }  # formes du relief
enum { SEC, EAU, ACIDE, LAVE, BANQUISE }  # ce qui remplit les creux

const FORMES := ["collines", "pics", "plateaux", "cratères", "dunes", "canyons", "terrasses", "aiguilles", "failles", "vallées"]

## t : teintes possibles du sol (début, fin) ; s, v : saturation et valeur ; ciel : teintes possibles.
## mer : part de surface noyée ; arbres, touffes, rochers : rangs dans Flore.
const TYPES: Array = [
	{
		"nom": "tempérée", "danger": "Gare aux tempêtes", "tempete": "Tempête",
		"air_jour": 18.0, "air_nuit": -45.0, "souffle": 1.0, "acide": 0.0, "calme": 1.0, "brume": 0.0,
		"formes": [COLLINES, VALLEES, TERRASSES, CANYONS, MESAS, AIGUILLES], "liquide": EAU, "mer": [0.0, 0.4],
		"t": [0.0, 1.0], "s": [0.35, 0.62], "v": [0.40, 0.58], "ciel": [0.50, 0.66], "libre": 0.45, "air": [0.7, 1.3],
		"arbres": [0, 4, 5, 6, 8, 9], "touffes": [0, 1, 4], "rochers": [0, 1], "parts": [0.15, 0.50, 0.28],
	},
	{
		"nom": "glacée", "danger": "Froid permanent", "tempete": "Blizzard",
		"air_jour": -18.0, "air_nuit": -65.0, "souffle": 1.0, "acide": 0.0, "calme": 1.0, "brume": 0.0,
		"formes": [PICS, FAILLES, COLLINES, CANYONS, AIGUILLES, CRATERES], "liquide": BANQUISE, "mer": [0.2, 0.5],
		"t": [0.45, 0.80], "s": [0.05, 0.32], "v": [0.70, 0.90], "ciel": [0.48, 0.80], "libre": 0.15, "air": [0.4, 0.9],
		"arbres": [1, 4, 10, 11], "touffes": [2, 3], "rochers": [0, 3], "parts": [0.18, 0.18, 0.28],
	},
	{
		"nom": "désertique", "danger": "Brûlante le jour, glaciale la nuit", "tempete": "Tempête de sable",
		"air_jour": 64.0, "air_nuit": -30.0, "souffle": 1.0, "acide": 0.0, "calme": 0.7, "brume": 0.0,
		"formes": [DUNES, MESAS, CANYONS, AIGUILLES, CRATERES, FAILLES], "liquide": SEC, "mer": [0.0, 0.0],
		"t": [-0.06, 0.15], "s": [0.35, 0.68], "v": [0.62, 0.84], "ciel": [0.02, 0.15], "libre": 0.35, "air": [0.8, 1.5],
		"arbres": [2, 11, 10, 7], "touffes": [0, 2, 3], "rochers": [0, 1, 2], "parts": [0.22, 0.12, 0.12],
	},
	{
		"nom": "toxique", "danger": "L'oxygène part plus vite", "tempete": "Pluie acide",
		"air_jour": 26.0, "air_nuit": -5.0, "souffle": 1.8, "acide": 1.0, "calme": 0.85, "brume": 0.09,
		"formes": [CRATERES, COLLINES, FAILLES, TERRASSES, AIGUILLES], "liquide": ACIDE, "mer": [0.12, 0.38],
		"t": [0.0, 1.0], "s": [0.22, 0.45], "v": [0.28, 0.42], "ciel": [0.14, 0.36], "libre": 0.25, "air": [1.0, 1.6],
		"arbres": [3, 6, 0, 7, 9], "touffes": [2, 4, 1], "rochers": [0, 2], "parts": [0.14, 0.42, 0.28],
	},
	{
		"nom": "océanique", "danger": "L'eau glace le corps", "tempete": "Ouragan",
		"air_jour": 21.0, "air_nuit": -20.0, "souffle": 1.0, "acide": 0.0, "calme": 0.8, "brume": 0.0,
		"formes": [COLLINES, VALLEES, AIGUILLES, TERRASSES, CRATERES], "liquide": EAU, "mer": [0.58, 0.76],
		"t": [0.0, 1.0], "s": [0.40, 0.65], "v": [0.42, 0.62], "ciel": [0.48, 0.62], "libre": 0.30, "air": [0.8, 1.3],
		"arbres": [5, 7, 6, 8], "touffes": [0, 1, 2], "rochers": [0, 2], "parts": [0.12, 0.50, 0.40],
	},
	{
		"nom": "volcanique", "danger": "Fournaise : la lave tue", "tempete": "Pluie de cendres",
		"air_jour": 58.0, "air_nuit": 44.0, "souffle": 1.2, "acide": 0.0, "calme": 0.8, "brume": 0.05,
		"formes": [FAILLES, CRATERES, PICS, CANYONS, AIGUILLES], "liquide": LAVE, "mer": [0.14, 0.34],
		"t": [-0.05, 0.10], "s": [0.08, 0.35], "v": [0.13, 0.26], "ciel": [-0.03, 0.09], "libre": 0.15, "air": [0.9, 1.6],
		"arbres": [11, 10, 3], "touffes": [3, 2], "rochers": [2, 3, 0], "parts": [0.30, 0.06, 0.07],
	},
	{
		"nom": "morte", "danger": "Sans air : chaud et froid extrêmes", "tempete": "Tempête",
		"air_jour": 72.0, "air_nuit": -90.0, "souffle": 1.3, "acide": 0.0, "calme": 1.0e6, "brume": 0.0,
		"formes": [CRATERES, FAILLES, COLLINES, PICS], "liquide": SEC, "mer": [0.0, 0.0],
		"t": [0.0, 1.0], "s": [0.0, 0.20], "v": [0.34, 0.68], "ciel": [0.6, 0.6], "libre": 0.0, "air": [0.0, 0.0],
		"arbres": [10], "touffes": [3], "rochers": [0, 1, 3], "parts": [0.34, 0.02, 0.02],
	},
	{
		"nom": "cristalline", "danger": "Tempêtes d'éclats coupants", "tempete": "Tempête d'éclats",
		"air_jour": 12.0, "air_nuit": -30.0, "souffle": 1.0, "acide": 1.3, "calme": 1.0, "brume": 0.0,
		"formes": [FAILLES, AIGUILLES, TERRASSES, PICS, MESAS], "liquide": EAU, "mer": [0.0, 0.25],
		"t": [0.0, 1.0], "s": [0.25, 0.48], "v": [0.55, 0.80], "ciel": [0.55, 0.95], "libre": 0.40, "air": [0.6, 1.2],
		"arbres": [10, 1, 3], "touffes": [3, 2], "rochers": [3, 2], "parts": [0.24, 0.30, 0.35],
	},
	{
		"nom": "luxuriante", "danger": "Brume épaisse : on s'y perd", "tempete": "Orage de spores",
		"air_jour": 27.0, "air_nuit": 4.0, "souffle": 0.8, "acide": 0.6, "calme": 0.6, "brume": 0.13,
		"formes": [COLLINES, VALLEES, TERRASSES, AIGUILLES, CANYONS], "liquide": EAU, "mer": [0.08, 0.4],
		"t": [0.0, 1.0], "s": [0.50, 0.78], "v": [0.28, 0.48], "ciel": [0.25, 0.60], "libre": 0.40, "air": [1.0, 1.5],
		"arbres": [0, 3, 5, 6, 7, 8, 9], "touffes": [0, 1, 2, 4], "rochers": [0, 2], "parts": [0.06, 0.55, 0.75],
	},
]
const HABITABLES := [TEMPEREE, OCEANIQUE, CRISTALLINE, LUXURIANTE]

const DEBUTS := ["Kel", "Or", "Thé", "Va", "Mir", "Sol", "Ny", "Bra", "Ty", "Eri", "Cal", "Zu", "Ar", "Lun", "Pho", "Gal", "Ix", "Dra", "Oz", "Hé", "Jun", "Sé"]
const MILIEUX := ["va", "ri", "no", "ta", "lé", "mo", "sha", "ki", "do", "ra", "", "", "bo", "xi"]
const FINS := ["ris", "dor", "nia", "thos", "lune", "x", "mar", "sis", "gon", "vel", "ne", "ph", "tan", "ulia", "ron"]

var type := TEMPEREE
var graine := 0
var nom := ""
var rayon := 1500.0
var gravite := 14.0
var parent := -1  # rang de la planète autour de laquelle tourne cette lune
var orbite := 20000.0
var phase := 0.0  # angle de départ sur l'orbite
var annee := 3600.0
var jour := 600.0
var tour := 0.0  # rotation de départ
var axe := Basis.IDENTITY  # inclinaison
# Relief
var forme := COLLINES
var amplitude := 1.0
var echelle := 1.0  # taille horizontale des formes
var monts := 0.0  # montagnes ajoutées aux formes douces
var liquide := SEC
var part_mer := 0.0
# Couleurs (Vector3 : rouge, vert, bleu)
var sol: Array[Vector3] = []  # creux, plaine x2, colline x2, roche x2, sommet
var mer_claire := Vector3.ZERO
var mer_sombre := Vector3.ZERO
var anneau := Vector3.ZERO
var anneau_bords := Vector2.ZERO  # zéro : pas d'anneaux
# Décor, dans l'ordre de Semis : rocher, touffe, arbre, touffe 2, arbre 2
var flore: Array[int] = []
var teintes: Array = []  # [couleur a, couleur b] par sorte
var densite := 1.0
var taille_arbre := 1.0
var _valeurs := {}


func _init(t: int, g: int, lune := false) -> void:
	type = t
	graine = g
	var h := RandomNumberGenerator.new()
	h.seed = g
	nom = DEBUTS[h.randi() % DEBUTS.size()] + MILIEUX[h.randi() % MILIEUX.size()] + FINS[h.randi() % FINS.size()]
	rayon = roundf(h.randf_range(330.0, 560.0) if lune else h.randf_range(1000.0, 1950.0))
	gravite = Reglages.GRAVITE * (h.randf_range(0.35, 0.5) if lune else h.randf_range(0.8, 1.2))
	jour = Reglages.JOURNEE * h.randf_range(0.8, 1.3)
	tour = h.randf() * TAU
	axe = Basis(Vector3(h.randfn(), 0, h.randfn()).normalized(), h.randf_range(0.0, 0.5))
	var f: Dictionary = TYPES[type]
	forme = f.formes[h.randi() % f.formes.size()]
	amplitude = h.randf_range(0.7, 1.35)
	echelle = h.randf_range(0.7, 1.45)
	monts = h.randf_range(0.0, 1.2) if h.randf() < 0.6 else 0.0
	part_mer = h.randf_range(f.mer[0], f.mer[1])
	if part_mer < 0.07:
		part_mer = 0.0
	liquide = f.liquide if part_mer > 0.0 else SEC
	for k: String in ["air_jour", "air_nuit"]:
		_valeurs[k] = f[k] + h.randf_range(-4.0, 4.0)
	_couleurs(h, f)
	_ciel(h, f)
	_flore(h, f)
	if not lune and h.randf() < 0.28:
		anneau_bords = Vector2(rayon + 1000.0, rayon * h.randf_range(1.9, 2.5) + 700.0)
		anneau = _rvb(h.randf(), h.randf_range(0.08, 0.45), h.randf_range(0.7, 0.95))


func fiche(cle: String) -> Variant:
	return _valeurs[cle] if _valeurs.has(cle) else TYPES[type][cle]


static func _rvb(t: float, s: float, v: float) -> Vector3:
	var c := Color.from_hsv(fposmod(t, 1.0), clampf(s, 0.0, 1.0), clampf(v, 0.0, 1.0))
	return Vector3(c.r, c.g, c.b)


func _couleurs(h: RandomNumberGenerator, f: Dictionary) -> void:
	var t := h.randf_range(f.t[0], f.t[1])
	var s := h.randf_range(f.s[0], f.s[1])
	var v := h.randf_range(f.v[0], f.v[1])
	var ecarts := [0.06, -0.08, 0.12, -0.15, 0.33, 0.5]
	var e: float = ecarts[h.randi() % ecarts.size()]
	if f.t[1] - f.t[0] < 0.9:
		e = clampf(e, -0.08, 0.08)  # types à teinte imposée
	var tr := t + [0.0, 0.5, 0.42, 0.1][h.randi() % 4] as float
	var sr := h.randf_range(0.06, 0.34)
	var vr := clampf(v * h.randf_range(0.5, 0.8), 0.10, 0.5)
	var creux := _rvb(t - e * 0.5, s * 1.1, v * 0.72)
	match type:
		OCEANIQUE:
			creux = _rvb(h.randf_range(0.06, 0.15), 0.32, 0.86)  # plages
		TOXIQUE:
			creux = _rvb(h.randf(), 0.8, 0.66)
		VOLCANIQUE:
			creux = _rvb(h.randf_range(-0.02, 0.07), 0.75, 0.34)
	sol = [creux, _rvb(t, s, v), _rvb(t + e * 0.35, s * 0.85, v * 1.08),
		_rvb(t + e, s * 0.9, v * 0.92), _rvb(t + e * 1.3, s * 0.75, v * 0.82),
		_rvb(tr, sr, vr), _rvb(tr + 0.04, sr * 0.8, vr * 1.25)]
	var somme := h.randf()
	sol.append(_rvb(t + 0.5, 0.06, 0.92) if somme < 0.5 else (_rvb(tr, sr * 1.6, vr * 1.7) if somme < 0.8 else _rvb(t + e, s * 1.1, 0.9)))
	var tm := h.randf_range(0.46, 0.64)
	if h.randf() < 0.3:
		tm = h.randf()  # mers de couleur étrange
	if type == TOXIQUE:
		tm = h.randf_range(0.12, 0.38) if h.randf() < 0.6 else h.randf_range(0.75, 0.95)
	mer_claire = _rvb(tm, 0.55, 0.72)
	mer_sombre = _rvb(tm + 0.05, 0.80, 0.26)
	if liquide == BANQUISE:
		mer_claire = _rvb(tm, 0.12, 0.94)
		mer_sombre = _rvb(tm, 0.42, 0.72)
	elif liquide == LAVE:
		mer_claire = Vector3(1.0, 0.62, 0.16)
		mer_sombre = Vector3(0.62, 0.10, 0.02)


## Le ciel et son couchant sont de couleurs opposées, comme sur Terre et sur Mars.
func _ciel(h: RandomNumberGenerator, f: Dictionary) -> void:
	var t := h.randf_range(f.ciel[0], f.ciel[1])
	if h.randf() < f.libre:
		t = h.randf()
	var air := h.randf_range(f.air[0], f.air[1])
	var c := _rvb(t, h.randf_range(0.55, 0.78), 1.0)
	_valeurs["beta"] = Vector3(pow(c.x, 1.3), pow(c.y, 1.3), pow(c.z, 1.3)) * 0.0037 * air
	var q := _rvb(t + 0.5 + h.randf_range(-0.09, 0.09), 0.78, 1.0)
	_valeurs["couchant"] = Vector3(0.18, 0.18, 0.18) + q * 1.9
	_valeurs["plein"] = Vector3.ONE * 0.92 + _rvb(t, 0.5, 1.0) * 0.18
	_valeurs["poussiere"] = (sol[3] * 0.6 + c * 0.25).clamp(Vector3.ONE * 0.1, Vector3.ONE * 0.72)
	if h.randf() < 0.18 and f.brume == 0.0 and type != MORTE:
		_valeurs["brume"] = h.randf_range(0.03, 0.09)


func _flore(h: RandomNumberGenerator, f: Dictionary) -> void:
	var a: Array = f.arbres.duplicate()
	var t: Array = f.touffes.duplicate()
	var arbre: int = a.pop_at(h.randi() % a.size())
	var touffe: int = t.pop_at(h.randi() % t.size())
	flore = [f.rochers[h.randi() % f.rochers.size()], touffe, arbre,
		t[h.randi() % t.size()] if t.size() else touffe, a[h.randi() % a.size()] if a.size() else arbre]
	densite = h.randf_range(0.45, 1.5)
	taille_arbre = h.randf_range(0.8, 1.5) if h.randf() < 0.65 else h.randf_range(2.0, 3.6)  # parfois des géants
	var vif := 0.35 if type in [GLACEE, MORTE, VOLCANIQUE] else 1.0
	teintes = [[sol[5], sol[6] * 1.15]]
	for i in 4:
		var x := h.randf()
		teintes.append([_rvb(x, h.randf_range(0.35, 0.7) * vif, h.randf_range(0.45, 0.85)),
			_rvb(x + [0.08, 0.5, 0.33, -0.12][h.randi() % 4], h.randf_range(0.4, 0.8) * vif, h.randf_range(0.6, 0.98))])
