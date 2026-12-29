class_name Matiere
extends RefCounted
## Les 30 matières du sol : une ligne de propriétés chacune, aucun cas particulier. Lois : docs/ETAPE7.md.

enum { GRANITE, BASALTE, OBSIDIENNE, VERRE, PONCE, SABLE, POUSSIERE, CENDRE, EBOULIS, ARGILE, FER, ROUILLE, MAGNETITE, GALLIUM,
	GRAPHITE, GOUDRON, CHARBON, CARBURE, SOUFRE, SEL, SALPETRE, GLACE, NEIGE, GAZ_GELE, METHANE, TOURBE, ALGUES, LEGERE, LUMIERE, FERROFLUIDE }
## Chimie de l'étoile, partagée par tout le système.
enum { SILICATEE, FERREUSE, CARBONEE, SOUFREE, SALEE, GLACEE }
const CHIMIES := ["silicatée", "ferreuse", "carbonée", "soufrée", "salée", "glacée"]
const PART_CHIMIES := [0.32, 0.17, 0.16, 0.12, 0.12, 0.11]
## Où une matière peut se trouver ; l'ordre est aussi celui des couleurs du relief.
enum { CREUX, HUMIDE, SECHE, COLLINE, PAROI, SOMMET }
const LIEUX := 6
## Motifs dessinés par relief.gdshader.
enum { UNI, RIDES, CRAQUELE, MOUCHETE, VEINE, BULLES }

const COL := {"nom": 0, "teinte": 1, "satur": 2, "valeur": 3, "mineral": 4, "adherence": 5, "allure": 6, "saut": 7, "durete": 8,
	"enfonce": 9, "inertie": 10, "conduction": 11, "eclat": 12, "motif": 13, "force": 14, "agressif": 15}
## mineral : part de la teinte du minéral local. adherence : 1 roche, 0 patinoire. durete : 1 roche, 0 matelas.
## enfonce : mètres. inertie : 0 la surface suit le soleil, 1 elle garde la chaleur. conduction : échange au contact.
const T := [
	["granite", 0.06, 0.12, 0.56, 0.75, 1.0, 1.0, 1.0, 1.0, 0.0, 0.6, 0.30, 0.0, MOUCHETE, 0.55, 0.0],
	["basalte", 0.62, 0.10, 0.25, 0.30, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 0.25, 0.0, BULLES, 0.35, 0.0],
	["obsidienne", 0.72, 0.30, 0.13, 0.10, 0.32, 1.0, 1.0, 1.15, 0.0, 0.7, 0.35, 0.9, VEINE, 0.4, 0.5],
	["verre", 0.42, 0.30, 0.66, 0.25, 0.26, 1.0, 1.0, 1.25, 0.0, 0.6, 0.30, 1.0, CRAQUELE, 0.45, 0.6],
	["ponce", 0.09, 0.10, 0.72, 0.35, 0.95, 1.0, 1.0, 0.60, 0.05, 0.15, 0.05, 0.0, BULLES, 0.8, 0.0],
	["sable", 0.11, 0.42, 0.78, 0.45, 0.70, 0.74, 0.85, 0.72, 0.16, 0.25, 0.10, 0.0, RIDES, 0.8, 0.0],
	["poussière fine", 0.08, 0.08, 0.55, 0.55, 0.62, 0.82, 0.9, 0.75, 0.14, 0.0, 0.08, 0.0, UNI, 0.0, 0.0],
	["cendre", 0.70, 0.05, 0.34, 0.15, 0.55, 0.68, 0.8, 0.62, 0.24, 0.10, 0.05, 0.0, RIDES, 0.3, 0.0],
	["éboulis", 0.07, 0.15, 0.48, 0.85, 0.50, 0.86, 0.95, 0.95, 0.03, 0.5, 0.20, 0.0, MOUCHETE, 1.0, 0.0],
	["argile", 0.045, 0.52, 0.56, 0.35, 0.80, 0.92, 0.95, 0.85, 0.05, 0.5, 0.25, 0.0, CRAQUELE, 0.7, 0.0],
	["fer nu", 0.58, 0.10, 0.50, 0.0, 0.85, 1.0, 1.0, 1.15, 0.0, 0.8, 1.0, 0.75, VEINE, 0.3, 0.0],
	["rouille", 0.035, 0.75, 0.56, 0.0, 0.88, 0.97, 1.0, 0.85, 0.05, 0.4, 0.35, 0.0, MOUCHETE, 0.7, 0.0],
	["magnétite", 0.66, 0.16, 0.17, 0.0, 0.95, 0.94, 0.85, 1.1, 0.0, 0.7, 0.70, 0.45, MOUCHETE, 0.4, 0.0],
	["gallium", 0.57, 0.07, 0.80, 0.0, 0.42, 1.0, 1.0, 0.9, 0.0, 0.7, 0.95, 1.0, UNI, 0.0, 0.0],
	["graphite", 0.64, 0.06, 0.21, 0.0, 0.20, 1.0, 1.0, 0.8, 0.0, 0.5, 0.80, 0.5, VEINE, 0.5, 0.0],
	["goudron", 0.08, 0.35, 0.09, 0.0, 1.0, 0.52, 0.45, 0.6, 0.12, 0.3, 0.20, 0.55, BULLES, 0.3, 0.0],
	["charbon", 0.70, 0.05, 0.12, 0.0, 0.85, 0.96, 1.0, 0.85, 0.03, 0.2, 0.15, 0.2, MOUCHETE, 0.5, 0.0],
	["carbure", 0.46, 0.28, 0.30, 0.0, 1.0, 1.0, 1.0, 1.3, 0.0, 0.7, 0.75, 0.6, CRAQUELE, 0.3, 1.0],
	["soufre", 0.150, 0.80, 0.86, 0.0, 0.85, 0.95, 1.0, 0.85, 0.04, 0.3, 0.10, 0.0, BULLES, 0.4, 0.35],
	["croûte de sel", 0.07, 0.05, 0.92, 0.0, 0.85, 1.0, 1.0, 0.8, 0.02, 0.35, 0.15, 0.15, CRAQUELE, 1.0, 0.0],
	["salpêtre", 0.13, 0.13, 0.84, 0.0, 0.85, 0.97, 1.0, 0.8, 0.03, 0.3, 0.12, 0.1, MOUCHETE, 0.5, 0.0],
	["glace", 0.55, 0.32, 0.86, 0.0, 0.10, 1.0, 1.0, 1.05, 0.0, 0.8, 0.55, 0.8, CRAQUELE, 0.4, 0.0],
	["neige", 0.58, 0.05, 0.94, 0.0, 0.72, 0.66, 0.8, 0.45, 0.30, 0.2, 0.03, 0.0, UNI, 0.0, 0.0],
	["gaz gelé", 0.50, 0.14, 0.93, 0.0, 0.45, 0.95, 1.0, 0.75, 0.05, 0.6, 0.45, 0.35, BULLES, 0.4, 0.0],
	["glace de méthane", 0.60, 0.42, 0.74, 0.0, 0.18, 1.0, 1.0, 0.95, 0.0, 0.7, 0.50, 0.6, VEINE, 0.5, 0.0],
	["tourbe", 0.09, 0.50, 0.28, 0.0, 0.85, 0.86, 1.35, 0.35, 0.12, 0.5, 0.12, 0.0, MOUCHETE, 0.5, 0.0],
	["tapis d'algues", 0.32, 0.55, 0.45, 0.0, 0.50, 1.0, 1.05, 0.6, 0.04, 0.4, 0.15, 0.0, MOUCHETE, 0.4, 0.0],
	["pierre légère", 0.12, 0.10, 0.74, 0.3, 0.9, 1.0, 1.0, 0.8, 0.0, 0.4, 0.15, 0.0, BULLES, 0.6, 0.0],
	["pierre de lumière", 0.50, 0.25, 0.85, 0.0, 0.80, 1.0, 1.0, 1.1, 0.0, 1.0, 0.45, 0.9, VEINE, 0.3, 0.0],
	["ferrofluide", 0.70, 0.20, 0.07, 0.0, 0.70, 0.9, 0.9, 0.9, 0.0, 0.7, 0.85, 1.0, UNI, 0.0, 0.0],
]
## Sans piège : seules matières de la planète de départ.
const SURES := [GRANITE, BASALTE, SABLE, ARGILE, TOURBE, ALGUES, NEIGE, PONCE, EBOULIS, ROUILLE]


static func lire(matiere: int, cle: String) -> Variant:
	return T[matiere][COL[cle]]


static func nom(matiere: int) -> String:
	return T[matiere][0] if matiere >= 0 else ""


## Chances de chaque matière selon les causes de la planète : {matière: [chance, lieux possibles]}.
static func chances(m: Monde) -> Dictionary:
	var t := m.t_moyenne
	var p := m.pression
	var e := m.eau
	var v := m.volcan
	var c := m.chimie
	var air := p > 0.0
	var sec := e < 0.15 or not air
	var r := {}
	var fe := c == FERREUSE
	var ca := c == CARBONEE
	var so := c == SOUFREE
	var se := c == SALEE
	var gl := c == GLACEE
	# Toujours possibles
	r[GRANITE] = [0.75 if c == SILICATEE else 0.15, [HUMIDE, COLLINE, PAROI, SOMMET]]
	r[BASALTE] = [0.14 + 0.8 * v, [HUMIDE, SECHE, COLLINE, PAROI, SOMMET]]
	r[EBOULIS] = [0.18 + (0.2 if m.t_jour > 45.0 else 0.0), [COLLINE, PAROI, SOMMET]]
	# Volcans
	if v > 0.35:
		r[OBSIDIENNE] = [0.35 + 0.6 * e, [CREUX, COLLINE, PAROI]]
		r[PONCE] = [0.6, [COLLINE, SOMMET]]
	if v > 0.45 and air:
		r[CENDRE] = [0.9, [HUMIDE, SECHE, COLLINE]]
	# Vent, eau, impacts
	if air and e < 0.6:
		r[SABLE] = [0.95 if sec else 0.40, [CREUX, SECHE, COLLINE]]
	elif air and m.liquide == Monde.EAU:
		r[SABLE] = [0.5, [CREUX]]
	if not air:
		r[POUSSIERE] = [1.2, [CREUX, HUMIDE, SECHE, SOMMET]]
	if c == SILICATEE and sec and (m.chaleur_etoile < 4000.0 or not air):
		r[VERRE] = [0.6, [CREUX, SECHE, COLLINE]]
	if air and e > 0.28 and t > -12.0:
		r[ARGILE] = [0.65, [CREUX, HUMIDE, COLLINE]]
	# Métaux
	if fe:
		r[FER] = [1.2 if p < 0.35 else 0.35, [HUMIDE, SECHE, COLLINE, PAROI]]
		r[MAGNETITE] = [0.65, [COLLINE, PAROI, SOMMET]]
		if air and e > 0.08:
			r[ROUILLE] = [1.3, [CREUX, HUMIDE, SECHE, COLLINE, PAROI]]
		if t > -5.0 and t < 60.0:
			r[GALLIUM] = [0.6, [CREUX, HUMIDE]]
	elif m.mineral == "fer" and air and e > 0.08:
		r[ROUILLE] = [0.35, [SECHE, COLLINE]]
	# Carbone
	if ca:
		r[GRAPHITE] = [1.0, [SECHE, COLLINE, PAROI]]
		r[CARBURE] = [0.65 + (0.4 if m.gravite > 15.0 else 0.0), [PAROI, SOMMET, COLLINE]]
		if t > -25.0:
			r[GOUDRON] = [0.9, [CREUX, HUMIDE]]
	if m.vie > 0.1 and (ca or m.vie > 0.55):
		r[CHARBON] = [0.7 if ca else 0.3, [COLLINE, PAROI]]
	# Soufre et sels
	if t < 110.0 and (so or v > 0.5):
		r[SOUFRE] = [1.3 if so else 0.4, [CREUX, HUMIDE, SECHE, COLLINE, SOMMET]]
	if se or (sec and air and t > -10.0):
		r[SEL] = [(1.3 if se else 0.25) * (1.0 if e < 0.6 else 0.5), [CREUX, HUMIDE, SECHE]]
	if se and e < 0.4:
		r[SALPETRE] = [0.9, [SECHE, COLLINE, SOMMET]]
	# Glaces
	if t < -4.0 and (e > 0.1 or gl) and v < 0.72:
		r[GLACE] = [0.7 + (0.6 if gl else 0.0), [CREUX, HUMIDE, COLLINE, PAROI]]
		if air:
			r[NEIGE] = [0.8, [SECHE, SOMMET, HUMIDE]]
	if t < (-35.0 if gl else -62.0):
		r[GAZ_GELE] = [1.1, [CREUX, HUMIDE, SECHE, SOMMET]]
	if t < -45.0 and (ca or gl):
		r[METHANE] = [0.9, [CREUX, COLLINE, HUMIDE]]
	# Vivant
	if m.vie > 0.1:
		if e > 0.3:
			r[TOURBE] = [2.2 * m.vie, [HUMIDE, CREUX]]
		r[ALGUES] = [2.6 * m.vie, [HUMIDE, SECHE]]
	return r


## Une matière par lieu.
static func repartir(m: Monde, h: RandomNumberGenerator, prudent: bool) -> Array[int]:
	var r := chances(m)
	var t: Array[int] = []
	for lieu in LIEUX:
		var choix: Array = []
		var poids := PackedFloat32Array()
		for x: int in r:
			if lieu in r[x][1] and not (prudent and x not in SURES):
				choix.append(x)
				# Une matière déjà choisie revient moins : du contraste, mais une planète cohérente.
				poids.append(maxf(r[x][0], 0.02) * (0.3 if x in t else 1.0))
		t.append(choix[h.rand_weighted(poids)] if choix else GRANITE)
	return t


## Température de la surface, en degrés. moyenne : au même lieu ; soleil, retard : part de soleil reçue maintenant et plus tôt.
static func surface(matiere: int, moyenne: float, ecart: float, soleil: float, retard: float, nuit: float) -> float:
	var i: float = T[matiere][COL.inertie]
	var t := moyenne + ecart * lerpf(1.45, 0.45, i) * (lerpf(soleil, retard, i) - 0.65)
	return maxf(t, lerpf(t, 26.0, nuit)) if matiere == LUMIERE else t
