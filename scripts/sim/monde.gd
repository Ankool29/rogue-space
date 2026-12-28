class_name Monde
extends RefCounted
## Fiche d'une planète : tout ce qui la distingue, tiré d'une graine.

enum { TEMPEREE, GLACEE, DESERTIQUE, TOXIQUE }

const TYPES: Array = [
	{
		"nom": "tempérée", "danger": "Gare aux tempêtes", "tempete": "Tempête",
		"air_jour": 18.0, "air_nuit": -45.0, "souffle": 1.0, "acide": 0.0, "calme": 1.0, "brume": 0.0,
		"beta": Vector3(0.0011, 0.0021, 0.0036), "couchant": Vector3(2.1, 0.66, 0.26), "plein": Vector3(1.0, 1.05, 1.1),
		"poussiere": Vector3(0.47, 0.35, 0.25),
		"sol": [Color(0.12, 0.30, 0.36), Color(0.16, 0.46, 0.36), Color(0.42, 0.52, 0.24), Color(0.62, 0.42, 0.22), Color(0.55, 0.30, 0.24),
			Color(0.33, 0.25, 0.36), Color(0.42, 0.31, 0.33), Color(0.88, 0.86, 0.92)],
		"decor": [Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1)], "parts": [0.17, 0.53, 0.25],
	},
	{
		"nom": "glacée", "danger": "Froid permanent", "tempete": "Blizzard",
		"air_jour": -18.0, "air_nuit": -65.0, "souffle": 1.0, "acide": 0.0, "calme": 1.0, "brume": 0.0,
		"beta": Vector3(0.0010, 0.0016, 0.0025), "couchant": Vector3(1.9, 0.85, 0.75), "plein": Vector3(0.95, 1.05, 1.15),
		"poussiere": Vector3(0.66, 0.72, 0.80),
		"sol": [Color(0.40, 0.60, 0.74), Color(0.72, 0.81, 0.88), Color(0.58, 0.74, 0.85), Color(0.52, 0.64, 0.78), Color(0.64, 0.66, 0.82),
			Color(0.28, 0.33, 0.46), Color(0.37, 0.37, 0.50), Color(0.93, 0.95, 0.98)],
		"decor": [Vector3(1.0, 1.25, 1.5), Vector3(2.6, 1.3, 1.9), Vector3(1, 1, 1)], "parts": [0.20, 0.20, 0.30],
	},
	{
		"nom": "désertique", "danger": "Brûlante le jour, glaciale la nuit", "tempete": "Tempête de sable",
		"air_jour": 64.0, "air_nuit": -30.0, "souffle": 1.0, "acide": 0.0, "calme": 0.7, "brume": 0.0,
		"beta": Vector3(0.0034, 0.0023, 0.0013), "couchant": Vector3(0.55, 0.80, 1.7), "plein": Vector3(1.05, 0.95, 0.85),
		"poussiere": Vector3(0.60, 0.36, 0.18),
		"sol": [Color(0.52, 0.28, 0.16), Color(0.80, 0.55, 0.30), Color(0.74, 0.44, 0.24), Color(0.66, 0.34, 0.19), Color(0.72, 0.42, 0.26),
			Color(0.45, 0.21, 0.15), Color(0.52, 0.29, 0.20), Color(0.88, 0.70, 0.48)],
		"decor": [Vector3(1.5, 0.95, 0.65), Vector3(2.8, 0.95, 0.6), Vector3(1, 1, 1)], "parts": [0.24, 0.10, 0.10],
	},
	{
		"nom": "toxique", "danger": "L'oxygène part plus vite", "tempete": "Pluie acide",
		"air_jour": 26.0, "air_nuit": -5.0, "souffle": 1.8, "acide": 1.0, "calme": 0.85, "brume": 0.10,
		"beta": Vector3(0.0022, 0.0034, 0.0012), "couchant": Vector3(1.9, 1.0, 0.3), "plein": Vector3(0.95, 1.08, 0.72),
		"poussiere": Vector3(0.36, 0.42, 0.16),
		"sol": [Color(0.56, 0.62, 0.10), Color(0.30, 0.28, 0.42), Color(0.22, 0.36, 0.30), Color(0.38, 0.25, 0.44), Color(0.46, 0.33, 0.36),
			Color(0.21, 0.17, 0.27), Color(0.28, 0.23, 0.31), Color(0.68, 0.74, 0.34)],
		"decor": [Vector3(0.8, 0.85, 1.0), Vector3(2.2, 0.75, 1.9), Vector3(1, 1, 1)], "parts": [0.14, 0.45, 0.25],
	},
]

const DEBUTS := ["Kel", "Or", "Thé", "Va", "Mir", "Sol", "Ny", "Bra", "Ty", "Eri", "Cal", "Zu", "Ar", "Lun", "Pho", "Gal"]
const MILIEUX := ["va", "ri", "no", "ta", "lé", "mo", "sha", "ki", "do", "ra", "", ""]
const FINS := ["ris", "dor", "nia", "thos", "lune", "x", "mar", "sis", "gon", "vel", "ne", "ph"]

var type := TEMPEREE
var graine := 0
var nom := ""
var rayon := 1500.0
var gravite := 14.0
var amplitude := 1.0
var sol: Array[Vector3] = []
var orbite := 20000.0
var phase := 0.0  # angle de départ sur l'orbite
var annee := 3600.0
var jour := 600.0
var tour := 0.0  # rotation de départ
var axe := Basis.IDENTITY  # inclinaison


func _init(t: int, g: int) -> void:
	type = t
	graine = g
	var h := RandomNumberGenerator.new()
	h.seed = g
	nom = DEBUTS[h.randi() % DEBUTS.size()] + MILIEUX[h.randi() % MILIEUX.size()] + FINS[h.randi() % FINS.size()]
	rayon = roundf(h.randf_range(1100.0, 1850.0))
	gravite = Reglages.GRAVITE * h.randf_range(0.85, 1.15)
	amplitude = h.randf_range(0.75, 1.2)
	jour = Reglages.JOURNEE * h.randf_range(0.85, 1.2)
	tour = h.randf() * TAU
	axe = Basis(Vector3(h.randfn(), 0, h.randfn()).normalized(), h.randf_range(0.0, 0.4))
	# Même famille de couleurs, jamais tout à fait la même teinte.
	var teinte := h.randf_range(-0.05, 0.05)
	var vif := h.randf_range(0.85, 1.15)
	for c: Color in TYPES[type].sol:
		var d := Color.from_hsv(fposmod(c.h + teinte, 1.0), clampf(c.s * vif, 0.0, 1.0), c.v)
		sol.append(Vector3(d.r, d.g, d.b))


func fiche(cle: String) -> Variant:
	return TYPES[type][cle]
