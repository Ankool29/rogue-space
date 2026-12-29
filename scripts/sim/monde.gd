class_name Monde
extends RefCounted
## Fiche d'une planète, déduite de quelques causes tirées au sort (éclairement, masse,
## rayon, eau, gaz, volcanisme, rotation). Lois et sources : docs/ETAPE5.md.

enum { TEMPEREE, GLACEE, DESERTIQUE, TOXIQUE, OCEANIQUE, VOLCANIQUE, MORTE, OEIL, CREPUSCULAIRE, LUXURIANTE, ETUVE, METHANE }
enum { COLLINES, PICS, MESAS, CRATERES, DUNES, CANYONS, TERRASSES, AIGUILLES, FAILLES, VALLEES }  # formes du relief
enum { AUCUNE, MAGNETIQUE, CRISTALLINE, FRACTALE, VIVANTE, INVERSEE }  # anomalies : docs/ETAPE6.md
const PIERRES := {MAGNETIQUE: Matiere.FERROFLUIDE, CRISTALLINE: Matiere.LUMIERE, INVERSEE: Matiere.LEGERE}  # matière propre à l'anomalie
enum { SEC, EAU, ACIDE, LAVE, BANQUISE }  # ce qui remplit les creux

const FORMES := ["collines", "pics", "plateaux", "cratères", "dunes", "canyons", "terrasses", "aiguilles", "failles", "vallées"]
## Le type n'est qu'un constat, posé à la fin : nom, danger, nom des tempêtes.
const TYPES := [
	["tempérée", "Gare aux tempêtes", "Tempête"], ["glacée", "Froid permanent", "Blizzard"],
	["désertique", "Rien pour s'abriter", "Tempête de sable"], ["toxique", "L'acide ronge, l'oxygène file", "Pluie acide"],
	["océanique", "L'eau glace le corps", "Ouragan"], ["volcanique", "La lave tue", "Pluie de cendres"],
	["morte", "Sans air : chaud et froid extrêmes", "Tempête"], ["œil", "Fournaise au centre, glace au dos", "Ouragan"],
	["crépusculaire", "Brûlante d'un côté, gelée de l'autre", "Tempête de sable"], ["luxuriante", "On s'y perd vite", "Orage"],
	["étuve", "Chaleur écrasante", "Pluie brûlante"], ["à méthane", "Un froid qui tue en une minute", "Pluie de méthane"],
]

const DEBUTS := ["Kel", "Or", "Thé", "Va", "Mir", "Sol", "Ny", "Bra", "Ty", "Eri", "Cal", "Zu", "Ar", "Lun", "Pho", "Gal", "Ix", "Dra", "Oz", "Hé", "Jun", "Sé"]
const MILIEUX := ["va", "ri", "no", "ta", "lé", "mo", "sha", "ki", "do", "ra", "", "", "bo", "xi"]
const FINS := ["ris", "dor", "nia", "thos", "lune", "x", "mar", "sis", "gon", "vel", "ne", "ph", "tan", "ulia", "ron"]
## Teinte, saturation, valeur des roches selon leur minéral dominant.
const MINERAUX := {
	"fer": [0.03, 0.55, 0.58], "soufre": [0.14, 0.55, 0.74], "carbone": [0.70, 0.08, 0.20], "silice": [0.10, 0.12, 0.76],
	"cuivre": [0.46, 0.34, 0.50], "manganèse": [0.80, 0.30, 0.42], "basalte": [0.62, 0.10, 0.28], "olivine": [0.24, 0.32, 0.46],
}

var type := TEMPEREE
var graine := 0
var nom := ""
var pourquoi := ""  # la cause la plus marquante, en une phrase
# Causes
var eclairement := 1.0  # Terre = 1
var chaleur_etoile := 5700.0  # température de l'étoile
var rayon := 1500.0
var gravite := 14.0
var eau := 0.5
var gaz := 1.0
var volcan := 0.0
var verrou := false  # une face toujours au soleil
var mineral := "fer"
# Orbite et rotation
var parent := -1  # rang de la planète autour de laquelle tourne cette lune
var orbite := 20000.0
var phase := 0.0
var annee := 3600.0
var jour := 600.0
var tour := 0.0
var axe := Basis.IDENTITY
# Conséquences : climat (degrés)
var pression := 1.0
var t_moyenne := 15.0
var t_latitude := 30.0  # écart équateur-pôles
var t_verrou := 0.0  # écart face éclairée - face sombre
var t_jour := 60.0  # écart jour-nuit
var t_altitude := 0.2  # degrés perdus par mètre
var gel := -2.0  # le liquide devient solide en dessous
var legerete := 0.0  # part du poids perdue à l'équateur
var marees := 0.0  # hauteur entre haute et basse mer
var vie := 0.0
var t_vie := 15.0  # température préférée des plantes
var givre := true  # de l'eau peut tomber en neige
# Relief
var forme := COLLINES
var amplitude := 1.0
var echelle := 1.0
var monts := 0.0
var liquide := SEC
var part_mer := 0.0
# Anomalie
var anomalie := AUCUNE
var force := 0  # 0 traces, 1 marquée, 2 totale
var champ := Vector3.UP  # axe magnétique
var respiration := 0.0
var etr_a := Vector3.ONE  # couleurs du sol étrange : corps, relief, creux
var etr_b := Vector3.ONE
var etr_creux := Vector3.ZERO
var etr_lueur := Vector3.ZERO  # lumière au fond des creux
# Matières du sol, une par lieu (Matiere.CREUX à SOMMET)
var chimie := 0
var matieres: Array[int] = []
var prudent := false  # planète de départ : pas de sol piégé
# Couleurs (Vector3 : rouge, vert, bleu)
var sol: Array[Vector3] = []  # creux, plaine humide, plaine sèche, colline x2, roche x2, sommet
var mer_claire := Vector3.ZERO
var mer_sombre := Vector3.ZERO
var anneau := Vector3.ZERO
var anneau_bords := Vector2.ZERO  # zéro : pas d'anneaux
# Décor, dans l'ordre de Semis : rocher, touffe, arbre, touffe 2, arbre 2
var flore: Array[int] = []
var teintes: Array = []
var densite := 1.0
var taille_arbre := 1.0
var _valeurs := {}


## causes : valeurs imposées ; ce qui manque est tiré au sort. "lune", "vivable", "etrange" : cas particuliers.
func _init(causes: Dictionary, g: int) -> void:
	graine = g
	var h := RandomNumberGenerator.new()
	h.seed = g
	var lune: bool = causes.get("lune", false)
	var vivable: bool = causes.get("vivable", false)
	nom = DEBUTS[h.randi() % DEBUTS.size()] + MILIEUX[h.randi() % MILIEUX.size()] + FINS[h.randi() % FINS.size()]
	eclairement = causes.get("eclairement", 1.0)
	chimie = causes.get("chimie", Matiere.SILICATEE)
	prudent = vivable
	chaleur_etoile = causes.get("chaleur_etoile", 5700.0)
	rayon = roundf(causes.get("rayon", h.randf_range(380.0, 680.0) if lune else h.randf_range(1250.0 if vivable else 900.0, 1950.0)))
	var densite_roche := h.randf_range(0.95, 1.25) if vivable else h.randf_range(0.6, 1.4)
	gravite = causes.get("gravite", Reglages.GRAVITE * clampf(rayon / 1500.0 * densite_roche, 0.30, 1.5))
	eau = causes.get("eau", h.randf_range(0.35, 0.85) if vivable else clampf(h.randf_range(-0.3, 1.05), 0.0, 1.0))
	gaz = causes.get("gaz", h.randf_range(0.8, 1.4) if vivable else exp(h.randfn(0.0, 0.8)))
	volcan = causes.get("volcan", h.randf_range(0.0, 0.3) if vivable else pow(h.randf(), 2.3))
	verrou = causes.get("verrou", false)
	mineral = MINERAUX.keys()[h.randi() % MINERAUX.size()]
	jour = causes.get("jour", Reglages.JOURNEE * (h.randf_range(0.25, 0.42) if h.randf() < 0.2 and not vivable else h.randf_range(0.75, 1.35)))
	tour = h.randf() * TAU
	if not verrou and not lune:
		axe = Basis(Vector3(h.randfn(), 0, h.randfn()).normalized(), h.randf_range(0.0, 0.6))
	_climat(h, vivable, lune)
	_eaux(h)
	_vivant(h)
	_reliefs(h)
	_nommer()
	_ciel(h)
	_couleurs(h)
	_flore(h)
	_etrangete(causes)
	if not lune and h.randf() < (0.35 if gravite > 14.0 else 0.18):
		anneau_bords = Vector2(rayon + 1000.0, rayon * h.randf_range(1.9, 2.5) + 700.0)
		anneau = _rvb(h.randf(), h.randf_range(0.08, 0.45), h.randf_range(0.7, 0.95))


func _climat(h: RandomNumberGenerator, vivable: bool, _lune: bool) -> void:
	# Rivage cosmique : l'air reste si l'éclairement est sous une limite en vitesse de libération puissance 4.
	var v2 := gravite / Reglages.GRAVITE * rayon / 1500.0
	var limite := 7.0 * v2 * v2 / (eclairement * exp(h.randfn(0.0, 0.5)) * (1.5 if chaleur_etoile < 4000.0 else 1.0))
	pression = 0.0
	if limite > 1.0 or vivable:
		pression = clampf(gaz * pow(maxf(limite, 1.0), 0.2) * sqrt(v2), 0.12, 4.5)
	# Équilibre thermique, puis effet de serre.
	var albedo := h.randf_range(0.12, 0.36)
	var serre := 33.0 * pow(pression, 0.6) * h.randf_range(0.7, 1.7)
	t_moyenne = 278.0 * pow(eclairement * (1.0 - albedo), 0.25) + serre - 273.0
	if vivable:
		t_moyenne = h.randf_range(8.0, 21.0)
	t_moyenne += volcan * volcan * 25.0
	# Un air épais transporte la chaleur et gomme les écarts.
	t_latitude = 45.0 * exp(-pression * 0.35) + 8.0
	t_jour = 0.0 if verrou else (120.0 * exp(-pression) + 18.0) * clampf(jour / Reglages.JOURNEE, 0.55, 1.3)
	t_verrou = (85.0 * exp(-pression * 0.5) + 22.0) if verrou else 0.0
	if verrou:
		t_latitude = 0.0
	t_altitude = 0.2 if pression > 0.0 else 0.0
	legerete = 0.0 if verrou else clampf(pow(200.0 / jour, 2.0) * 0.55, 0.0, 0.6)


func _eaux(h: RandomNumberGenerator) -> void:
	liquide = SEC
	givre = eau > 0.12 and pression > 0.0
	if volcan > 0.72:
		liquide = LAVE
		part_mer = remap(volcan, 0.72, 1.0, 0.12, 0.36)
		gel = t_moyenne + (0.0 if verrou else -0.17 * t_jour)  # croûte la nuit, ou sur la face sombre
	elif pression > 0.7 and volcan > 0.45 and eau > 0.2 and t_moyenne > -30.0:
		liquide = ACIDE
		part_mer = eau * 0.45
		gel = -45.0
	elif pression > 0.5 and t_moyenne < -68.0:
		liquide = EAU  # méthane : même comportement, autre couleur, autre gel
		part_mer = clampf(eau * 0.7, 0.1, 0.6)
		gel = -400.0
	elif eau > 0.1 and pression > 0.0 and t_moyenne + t_verrou * 0.7 > -14.0 and t_moyenne < 80.0:
		liquide = EAU
		part_mer = pow(eau, 1.4) * 0.8
		gel = -h.randf_range(0.0, 6.0)  # plus ou moins salée
	elif eau > 0.15 and t_moyenne < -5.0:
		liquide = BANQUISE
		part_mer = eau * 0.55
	if part_mer < 0.06:
		part_mer = 0.0
		liquide = SEC


func _vivant(h: RandomNumberGenerator) -> void:
	vie = 0.0
	if pression < 0.2 or eau < 0.08 or volcan > 0.72:
		return
	var confort := 1.0 - smoothstep(18.0, 52.0, absf(t_moyenne - 18.0))
	if verrou:
		confort = maxf(confort, 0.45)  # l'anneau de crépuscule
	vie = confort * clampf(eau * 1.7, 0.0, 1.0) * h.randf_range(0.6, 1.0) * (0.6 if liquide == ACIDE else 1.0)
	t_vie = clampf(t_moyenne, -22.0, 48.0)


func _reliefs(h: RandomNumberGenerator) -> void:
	# Ce qui sculpte : impacts sans air, vent au sec, eau ailleurs, magma sur les mondes jeunes.
	var choix: Array
	if volcan > 0.72:
		choix = [FAILLES, FAILLES, PICS, CRATERES, CANYONS]
	elif pression < 0.2:
		choix = [CRATERES, CRATERES, CRATERES, FAILLES, COLLINES]
	elif eau < 0.12:
		choix = [DUNES, DUNES, MESAS, CANYONS, AIGUILLES]
	elif t_moyenne < -18.0:
		choix = [PICS, PICS, FAILLES, COLLINES, CANYONS]
	else:
		choix = [VALLEES, COLLINES, TERRASSES, AIGUILLES, CANYONS, MESAS]
	forme = choix[h.randi() % choix.size()]
	var leger := Reglages.GRAVITE / gravite
	amplitude = clampf(h.randf_range(0.75, 1.2) * pow(leger, 0.6), 0.55, 1.6)
	echelle = h.randf_range(0.7, 1.45)
	monts = clampf((volcan * 0.9 + h.randf_range(-0.25, 0.7)) * pow(leger, 0.8), 0.0, 1.4)


func _nommer() -> void:
	var chaud := t_moyenne + t_jour * 0.35
	if liquide == LAVE:
		type = VOLCANIQUE
		pourquoi = "Jeune et brûlante à l'intérieur"
	elif pression <= 0.0:
		type = GLACEE if liquide == BANQUISE else MORTE
		pourquoi = "Trop légère pour garder son air" if gravite < 11.0 else "Son étoile a soufflé son air"
	elif verrou:
		type = OEIL if part_mer > 0.0 and liquide == EAU else CREPUSCULAIRE
		pourquoi = "Toujours la même face au soleil"
	elif gel < -300.0:
		type = METHANE
		pourquoi = "Si froid que le gaz devient mer"
	elif liquide == ACIDE:
		type = TOXIQUE
		pourquoi = "Ses volcans ont empoisonné ses mers"
	elif t_moyenne > 52.0 and pression > 0.9:
		type = ETUVE
		pourquoi = "Son air épais piège la chaleur"
	elif part_mer > 0.52 and liquide == EAU:
		type = OCEANIQUE
		pourquoi = "Presque toute couverte d'eau"
	elif t_moyenne < -16.0:
		type = GLACEE
		pourquoi = "Loin de son étoile"
	elif vie > 0.62:
		type = LUXURIANTE
		pourquoi = "Ni trop chaude, ni trop froide, et humide"
	elif vie > 0.16:
		type = TEMPEREE
		pourquoi = "À bonne distance de son étoile"
	else:
		type = DESERTIQUE
		pourquoi = "L'eau a disparu"
	if type in [OEIL, CREPUSCULAIRE, VOLCANIQUE, MORTE, METHANE, TOXIQUE]:
		pass  # leur cause principale est plus parlante
	elif legerete > 0.25:
		pourquoi = "Tourne si vite qu'on s'allège à l'équateur"
	elif gravite < 7.5 and pression > 0.0:
		pourquoi = "Pesanteur faible : tout y pousse haut"
	elif gravite > 18.0:
		pourquoi = "Pesanteur écrasante"
	_valeurs = {
		"nom": TYPES[type][0], "danger": TYPES[type][1], "tempete": TYPES[type][2],
		"souffle": 1.3 if pression <= 0.0 else (1.8 if liquide == ACIDE else lerpf(1.1, 0.8, vie)),
		"acide": 1.0 if liquide == ACIDE else 0.0,
		"calme": 1.0e6 if pression <= 0.0 else clampf(1.15 - pression * 0.12, 0.55, 1.1),
		"brume": 0.0,
	}
	if type == DESERTIQUE and chaud > 42.0:
		_valeurs["danger"] = "Brûlante le jour, glaciale la nuit"
	if pression > 2.6:
		_valeurs["brume"] = 0.07
	if type == ETUVE:
		_valeurs["brume"] = 0.10
	elif type == LUXURIANTE and eau > 0.6:
		_valeurs["brume"] = 0.08


func fiche(cle: String) -> Variant:
	return _valeurs[cle]


static func _rvb(t: float, s: float, v: float) -> Vector3:
	var c := Color.from_hsv(fposmod(t, 1.0), clampf(s, 0.0, 1.0), clampf(v, 0.0, 1.0))
	return Vector3(c.r, c.g, c.b)


## L'air diffuse selon ses gaz et ses poussières ; le couchant prend la couleur opposée.
func _ciel(h: RandomNumberGenerator) -> void:
	var t := h.randf_range(0.54, 0.62)  # azote : bleu
	var roche: Array = MINERAUX[mineral]
	var x := h.randf()
	if gel < -300.0:
		t = h.randf_range(0.07, 0.12) if x < 0.6 else h.randf_range(0.45, 0.52)
	elif liquide == ACIDE or type == ETUVE:
		t = h.randf_range(0.10, 0.20) if x < 0.55 else h.randf_range(0.25, 0.38)
	elif eau < 0.12 or liquide == LAVE:
		t = roche[0] + h.randf_range(-0.04, 0.04)  # poussière du sol en suspension
	elif chaleur_etoile < 4000.0:
		t = h.randf_range(0.0, 0.12) if x < 0.4 else h.randf_range(0.44, 0.58)
	elif x < 0.30:
		t = h.randf()  # gaz rares
	var c := _rvb(t, h.randf_range(0.55, 0.78), 1.0)
	var force := 0.0037 * pow(clampf(pression, 0.0, 2.2), 0.7)
	_valeurs["beta"] = Vector3(pow(c.x, 1.3), pow(c.y, 1.3), pow(c.z, 1.3)) * force
	_valeurs["couchant"] = Vector3(0.18, 0.18, 0.18) + _rvb(t + 0.5 + h.randf_range(-0.09, 0.09), 0.78, 1.0) * 1.9
	_valeurs["plein"] = Vector3.ONE * 0.92 + _rvb(t, 0.5, 1.0) * 0.18
	var poudre := _rvb(roche[0], roche[1] * 0.8, 0.55)
	if type in [GLACEE, METHANE]:
		poudre = Vector3(0.66, 0.72, 0.80)
	_valeurs["poussiere"] = (poudre * 0.7 + c * 0.2).clamp(Vector3.ONE * 0.1, Vector3.ONE * 0.75)


func _couleurs(h: RandomNumberGenerator) -> void:
	# Le sol est fait de matières : sa couleur en découle, nuancée par le minéral et la lumière du lieu.
	matieres = Matiere.repartir(self, h, prudent)
	var r: Array = MINERAUX[mineral]
	var nt := h.randf_range(-0.035, 0.035)
	var nv := h.randf_range(0.86, 1.14)
	var plante := _feuillage(h)
	var c: Array[Vector3] = []
	for x in matieres:
		var l: Array = Matiere.T[x]
		var v := _rvb(l[1] + nt, l[2], l[3] * nv)
		v = v.lerp(_rvb(r[0] + nt, r[1], clampf((r[2] + l[3]) * 0.5, 0.15, 0.85) * nv), l[4])
		if x == Matiere.ALGUES:
			v = _rvb(plante.x, plante.y * 0.9, clampf(plante.z, 0.18, 0.62))
		elif x == Matiere.TOURBE:
			v = v.lerp(_rvb(plante.x, plante.y * 0.7, clampf(plante.z * 0.7, 0.12, 0.4)), 0.55)
		elif liquide == LAVE and l[4] > 0.0:
			v *= 0.6
		c.append(v)
	sol = [c[0], c[1], c[2], c[3], c[3] * 0.80, c[4], c[4] * 1.25, c[5]]
	# Liquide
	var tm := 0.52 + h.randf_range(-0.05, 0.10)
	if h.randf() < 0.22:
		tm = [0.0, 0.92, 0.80, 0.38, 0.12][h.randi() % 5]  # algues, sels, métaux dissous
	mer_claire = _rvb(tm, 0.55, 0.72)
	mer_sombre = _rvb(tm + 0.05, 0.80, 0.26)
	if gel < -300.0:
		mer_claire = _rvb(0.08, 0.65, 0.50)
		mer_sombre = _rvb(0.06, 0.75, 0.13)
	elif liquide == ACIDE:
		tm = h.randf_range(0.14, 0.36)
		mer_claire = _rvb(tm, 0.65, 0.78)
		mer_sombre = _rvb(tm + 0.05, 0.85, 0.32)
	elif liquide == BANQUISE:
		mer_claire = _rvb(tm, 0.12, 0.94)
		mer_sombre = _rvb(tm, 0.42, 0.72)
	elif liquide == LAVE:
		mer_claire = Vector3(1.0, 0.62, 0.16)
		mer_sombre = Vector3(0.62, 0.10, 0.02)


## Teinte, saturation, valeur des feuilles selon la lumière de l'étoile.
func _feuillage(h: RandomNumberGenerator) -> Vector3:
	if chaleur_etoile < 4000.0:
		# Peu de lumière visible : tout absorber, donc sombre.
		return Vector3([0.78, 0.92, 0.62, 0.02, 0.35][h.randi() % 5] + h.randf_range(-0.04, 0.04), h.randf_range(0.25, 0.6), h.randf_range(0.14, 0.30))
	if chaleur_etoile > 7000.0:
		# Trop de bleu : du vert au jaune et au rouge.
		return Vector3(fposmod(h.randf_range(-0.06, 0.30), 1.0), h.randf_range(0.55, 0.8), h.randf_range(0.45, 0.7))
	if h.randf() < 0.55:
		return Vector3(h.randf_range(0.20, 0.44), h.randf_range(0.45, 0.7), h.randf_range(0.36, 0.56))
	return Vector3(h.randf(), h.randf_range(0.4, 0.7), h.randf_range(0.36, 0.58))


func _flore(h: RandomNumberGenerator) -> void:
	# Rangs dans Flore.
	var arbres: Array
	var touffes: Array
	if vie > 0.1:
		if t_vie < 2.0:
			arbres = [4, 4, 11, 0]
			touffes = [0, 4]
		elif eau < 0.3:
			arbres = [2, 2, 9, 11]
			touffes = [0, 2]
		elif t_vie > 26.0:
			arbres = [5, 3, 8, 7, 0]
			touffes = [1, 1, 2, 4]
		else:
			arbres = [0, 4, 6, 8, 9, 5, 7]
			touffes = [0, 1, 2, 4]
		if gravite < 9.0:
			arbres.append_array([6, 6, 9])  # légers : ballons et parasols
	else:
		arbres = [1, 10] if t_moyenne < -10.0 else [10]
		touffes = [3]
	var arbre: int = arbres[h.randi() % arbres.size()]
	var touffe: int = touffes[h.randi() % touffes.size()]
	var rochers: Array = [0, 1]
	if volcan > 0.5:
		rochers = [2, 2, 3]
	elif pression <= 0.0:
		rochers = [0, 0, 3]
	flore = [rochers[h.randi() % rochers.size()], touffe, arbre, touffes[h.randi() % touffes.size()], arbres[h.randi() % arbres.size()]]
	var cristaux := 0.22 if mineral in ["silice", "cuivre", "manganèse"] else 0.05
	_valeurs["parts"] = [0.14 if vie > 0.1 else 0.28, 0.12 + 0.45 * vie if vie > 0.1 else cristaux, 0.12 + 0.62 * vie * h.randf_range(0.5, 1.2) if vie > 0.1 else cristaux * 0.8]
	densite = h.randf_range(0.9, 1.6)
	taille_arbre = clampf(pow(Reglages.GRAVITE / gravite, 1.4) * h.randf_range(0.8, 1.6), 0.45, 4.0)
	teintes = [[sol[5], sol[6] * 1.1]]
	var f := _feuillage(h)
	for i in 4:
		if vie > 0.1:
			var a := _rvb(f.x + h.randf_range(-0.05, 0.05), f.y * h.randf_range(0.85, 1.15), f.z * h.randf_range(0.9, 1.4))
			# Fleurs et chapeaux : pour être vus, donc n'importe quelle couleur vive.
			teintes.append([a, _rvb(h.randf(), h.randf_range(0.45, 0.8), h.randf_range(0.65, 0.98)) if h.randf() < 0.6 else _rvb(f.x + 0.08, f.y, f.z * 1.6)])
		else:
			var c: Array = MINERAUX[mineral]
			teintes.append([_rvb(c[0] + 0.03, c[1] + 0.15, 0.6), _rvb(c[0] + h.randf_range(-0.1, 0.1), c[1], 0.95)])


## Une cause de plus : elle marque le sol et la flore sans effacer le climat.
## Son propre hasard : le reste de la planète ne change pas.
func _etrangete(causes: Dictionary) -> void:
	if not causes.get("etrange", false) and not causes.has("anomalie"):
		return
	var h := RandomNumberGenerator.new()
	h.seed = graine ^ 0xa110
	# Ce qui favorise chaque anomalie.
	var poids := [0.0,
		0.5 * gravite / Reglages.GRAVITE + (0.5 if jour < Reglages.JOURNEE * 0.6 else 0.0),
		0.35 + 0.5 * eau + (0.3 if volcan > 0.4 else 0.0),
		0.75,
		0.35 + 1.5 * vie,
		clampf(1.5 - 1.1 * gravite / Reglages.GRAVITE, 0.3, 1.2)]
	anomalie = causes.get("anomalie", h.rand_weighted(PackedFloat32Array(poids)))
	force = causes.get("force", [0, 1, 1, 1, 2, 2][h.randi() % 6])
	champ = (axe.inverse() * Vector3.UP + Vector3(h.randfn(), h.randfn(), h.randfn()) * 0.28).normalized()
	var t := h.randf()
	var teinte_a := Vector3.ONE  # flore étrange
	var teinte_b := Vector3.ONE
	match anomalie:
		MAGNETIQUE:
			var x: Array = [[0.62, 0.14, 0.13, 0.03, 0.62, 0.42], [0.04, 0.35, 0.15, 0.08, 0.60, 0.55], [0.58, 0.25, 0.17, 0.55, 0.20, 0.55]][h.randi() % 3]
			etr_a = _rvb(x[0], x[1], x[2])
			etr_b = _rvb(x[3], x[4], x[5])
			etr_creux = etr_a * 0.6
			teinte_a = _rvb(x[0], x[1], 0.30)
			teinte_b = _rvb(x[3], x[4], 0.75)
		CRISTALLINE:
			etr_a = _rvb(t, h.randf_range(0.30, 0.55), 0.52)
			etr_b = _rvb(t + h.randf_range(-0.10, 0.10), 0.30, 0.95)
			etr_creux = _rvb(t, 0.6, 0.16)
			teinte_a = _rvb(t, 0.45, 0.62)
			teinte_b = _rvb(t + 0.08, 0.22, 1.0)
		FRACTALE:
			var u: float = t + [0.12, 0.33, 0.5][h.randi() % 3]
			etr_a = _rvb(t, 0.55, 0.36)
			etr_b = _rvb(u, 0.50, 0.90)
			etr_creux = etr_a
			teinte_a = _rvb(t, 0.6, 0.45)
			teinte_b = _rvb(u, 0.6, 0.95)
		VIVANTE:
			var x: Array = [[0.02, 0.42, 0.66, 0.98, 0.62, 0.34], [0.07, 0.42, 0.46, 0.04, 0.55, 0.20], [0.03, 0.55, 0.86, 0.93, 0.60, 0.48], [0.80, 0.30, 0.56, 0.86, 0.55, 0.26]][h.randi() % 4]
			etr_a = _rvb(x[0], x[1], x[2])
			etr_b = _rvb(x[0] + 0.03, x[1] * 0.7, x[2] * 1.18)
			etr_creux = _rvb(x[3], x[4], x[5])
			teinte_a = _rvb(x[3], x[4], x[5] * 1.3)
			teinte_b = _rvb(x[0] + 0.05, x[1] * 0.8, 0.95)
			respiration = 2.2 * smoothstep(-25.0, 0.0, t_moyenne)  # engourdie par le froid
		INVERSEE:
			var r: Array = MINERAUX[mineral]
			etr_a = _rvb(r[0], r[1] * 0.8, clampf(r[2] * 0.75, 0.22, 0.5))
			etr_b = _rvb(r[0] + 0.05, r[1] * 0.5, clampf(r[2] * 1.3, 0.45, 0.85))
			etr_creux = _rvb(t, 0.5, 0.13)
			teinte_a = _rvb(t, 0.45, 0.42)
			teinte_b = _rvb(t + 0.12, 0.5, 0.92)
	if anomalie == CRISTALLINE and (volcan > 0.55 or liquide == LAVE):
		etr_a *= 0.55
		etr_b *= 0.7
		etr_lueur = Vector3(1.0, 0.36, 0.06)
	# Formes propres à l'anomalie ; les plantes ordinaires restent hors des zones étranges.
	var formes: Array = [[], [4, 5, 12, 3], [2, 6, 13, 3], [5, 7, 14, 7], [6, 8, 15, 4], [0, 9, 16, 0]][anomalie]
	if force > 0:
		flore[0] = formes[0]
		teintes[0] = [etr_a * 1.1, etr_b]
	var libre := flore[1]  # plante ordinaire du sol
	flore[1] = formes[1]
	flore[2] = formes[2]
	teintes[1] = [teinte_a, teinte_b]
	teintes[2] = [teinte_a, teinte_b]
	if force == 2:
		flore[3] = formes[3] if anomalie != INVERSEE else libre
		flore[4] = 7 if anomalie == VIVANTE else formes[2]
		if anomalie != INVERSEE:
			teintes[3] = [teinte_b * 0.8, teinte_a * 1.3]
		teintes[4] = [teinte_a * 1.25, teinte_b * 0.85]
	var parts: Array = _valeurs["parts"]
	parts[1] = maxf(parts[1], 0.20)
	parts[2] = maxf(parts[2], 0.18)


## Vrai si la flore étrange ne plie pas au vent.
func rigide() -> bool:
	return anomalie in [MAGNETIQUE, CRISTALLINE]


## Les sols de la planète, sans doublon.
func sols() -> String:
	var t: Array[String] = []
	for x in matieres:
		if Matiere.nom(x) not in t:
			t.append(Matiere.nom(x))
	return ", ".join(t)
