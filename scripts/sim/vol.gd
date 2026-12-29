class_name Vol
extends RefCounted
## Simulation du vaisseau, en coordonnées de la planète (centre = 0). Aucun affichage ici.

signal contact(resultat: String, vitesse: float)  # "pose", "brutal", "rate", "frotte"
signal decollage
signal arrive

var relief: Relief
var pos := Vector3.ZERO
var vit := Vector3.ZERO
var base := Basis.IDENTITY  # avant = -z
var train := true  # true : mode atterrissage
var pose := true
var gaz := 0.0
var manche := Vector2.ZERO  # x : droite, y : haut
var alt := 0.0  # au-dessus du rayon moyen
var alt_sol := 0.0  # sous les pieds
var roulis := 0.0  # inclinaison visuelle
var assiette := 0.0  # inclinaison visuelle en mode atterrissage
var panne := false  # réservoir vide
var peut_decoller := true
var vent := Vector3.ZERO  # accélération due à la tempête
var aide := false  # l'aide au redressement agit
var propulsion := false
var but := Vector3.ZERO  # centre de la planète visée
var arrivee := 0.0  # distance d'arrêt à ce centre
var obstacles := PackedVector4Array()  # centre et rayon à contourner
var _allure_max := 1500.0  # selon la distance, pour des trajets de durée semblable
var _redresse := 0.0  # secondes de remise à plat après l'arrivée
var matiere := 0  # sous le vaisseau posé
var _taux := Vector2.ZERO


func _init(r: Relief, depart: Vector3) -> void:
	relief = r
	var h := depart.normalized()
	pos = h * (relief.rayon + relief.hauteur_sol(h) + 5.0)
	base = _horizontale(h, Vector3.UP.cross(h))
	_poser(_sous_les_pieds())
	_mesurer()


static func _horizontale(haut: Vector3, avant: Vector3) -> Basis:
	var f := avant - haut * avant.dot(haut)
	if f.length_squared() < 0.0001:
		f = haut.cross(Vector3.RIGHT if absf(haut.x) < 0.9 else Vector3.UP)
	f = f.normalized()
	return Basis(f.cross(haut), haut, -f)


func vitesse_verticale() -> float:
	return vit.dot(pos.normalized())


func changer_planete(r: Relief, p: Vector3, v: Vector3, b: Basis) -> void:
	relief = r
	pos = p
	vit = v
	base = b.orthonormalized()
	_mesurer()


func propulser(oui: bool) -> void:
	propulsion = oui and alt > Reglages.PROPULSION_ALT and not panne
	if propulsion:
		train = false
		_allure_max = clampf(pos.distance_to(but) / 28.0, 700.0, Reglages.PROPULSION_MAX)
	gaz = 0.6
	_taux = Vector2.ZERO


## Pilote automatique vers la planète visée, en contournant ce qui gêne.
func _propulser(dt: float) -> void:
	var vers := but - pos
	var loin := vers.length()
	var dir := vers / loin
	var pres := INF
	for o in obstacles:
		var c := Vector3(o.x, o.y, o.z) - pos
		var l := c.dot(dir)
		var e := c - dir * l
		if l > 0.0 and l < loin and e.length() < o.w and l < pres:
			pres = l
			var cote := -e.normalized() if e.length() > 1.0 else base.y
			vers = c + cote * o.w * 1.3
			if c.length() < o.w * 1.35:
				vers = cote - c.normalized() * 0.6  # tout près : on s'écarte d'abord
	dir = vers.normalized()
	var avant := -base.z
	var angle := avant.angle_to(dir)
	if angle > 0.001:
		var axe := avant.cross(dir)
		axe = axe.normalized() if axe.length() > 0.0001 else base.y
		base = base.rotated(axe, angle * minf(1.0, 2.0 * dt) if angle < 0.6 else 1.2 * dt)
	avant = -base.z
	var allure := clampf((loin - arrivee) / 7.0, 260.0, _allure_max) * pow(maxf(avant.dot(dir), 0.0), 2.0)
	vit = vit.lerp(avant * allure, 1.0 - exp(-1.3 * dt))
	roulis = lerpf(roulis, 0.0, 1.0 - exp(-4.0 * dt))
	if panne or manche.length() > 0.6:
		propulser(false)
	elif loin < arrivee + 200.0:
		propulser(false)
		gaz = 0.4
		_redresse = 6.0
		arrive.emit()


func basculer_train() -> void:
	if pose:
		return
	train = not train
	gaz = 0.5
	_taux = Vector2.ZERO


func pas(dt: float) -> void:
	aide = false
	if pose:
		vit = Vector3.ZERO
		if gaz < 0.58 or not peut_decoller:
			if relief.monde.marees > 0.0 and relief.profondeur(pos.normalized()) > 0.0 and not relief.perche(pos):
				_poser(_sous_les_pieds())  # flotte avec la marée
			return
		pose = false
		vit = pos.normalized() * 2.0
		decollage.emit()
	var avant_haut := pos.normalized()
	if propulsion:
		_propulser(dt)
	elif train:
		_atterrissage(dt, avant_haut)
	else:
		_croisiere(dt, avant_haut)
	vit += vent * dt
	var place := pos
	pos += vit * dt
	if relief.structures and _heurter(place):
		return
	# Le nez suit la courbure de la planète, de moins en moins en s'éloignant.
	var haut := pos.normalized()
	var axe := avant_haut.cross(haut)
	if axe.length_squared() > 1.0e-14:
		var suivi := 1.0 - smoothstep(600.0, 2500.0, alt)
		base = base.rotated(axe.normalized(), avant_haut.angle_to(haut) * suivi)
	base = base.orthonormalized()
	_mesurer()
	if alt_sol < 12.0:
		_toucher()


## Choc contre le dessous ou le flanc d'une île, d'une arche, d'une géode.
func _heurter(place: Vector3) -> bool:
	if pos.length() - relief.rayon > relief.haut or relief.perche(pos) or not relief.dans(pos, 2.5):
		return false
	if vit.length() > 22.0:
		_rater(vit.length())
		return true
	if relief.perche(place) or relief.dans(place, 2.5):
		return false  # déjà au contact : on laisse sortir
	pos = place
	vit *= -0.35
	contact.emit("frotte", 1.0)
	_mesurer()
	return true


func _croisiere(dt: float, haut: Vector3) -> void:
	var atmo := clampf(1.0 - alt / 600.0, 0.0, 1.0)
	_taux = _taux.lerp(Vector2(manche.y * Reglages.TANGAGE, -manche.x * Reglages.LACET), 1.0 - exp(-5.0 * dt))
	base = base.rotated(base.x, _taux.x * dt)
	base = base.rotated(base.y, _taux.y * dt)
	var avant := -base.z
	if _redresse > 0.0:
		_redresse = 0.0 if manche.length() > 0.2 else _redresse - dt
		var plat := avant - haut * avant.dot(haut)
		plat = plat.normalized() if plat.length() > 0.05 else base.y
		var axe := avant.cross(plat)
		if axe.length() > 0.01:
			base = base.rotated(axe.normalized(), minf(avant.angle_to(plat), 1.0 * dt))
			avant = -base.z
	# Remet les ailes à plat, sauf quand le nez pointe vers le haut ou le bas.
	var poids := (1.0 - pow(avant.dot(haut), 2.0)) * (1.0 - smoothstep(900.0, 2500.0, alt))
	var angle := atan2(base.x.dot(haut), base.y.dot(haut))
	base = base.rotated(avant, angle * poids * minf(1.0, 1.8 * dt))
	# Aide : relève le nez si le sol arrive trop vite.
	if alt < relief.haut + 150.0:
		var futur := pos + vit * 1.1
		var d := futur.normalized()
		var marge := futur.length() - relief.rayon - (relief.hauteur(d) if relief.structures == null else relief.sous(futur))
		if marge < 14.0 and avant.dot(haut) < 0.5:
			aide = true
			base = base.rotated(base.x, clampf((14.0 - marge) / 25.0, 0.0, 1.0) * 1.0 * dt)
	avant = -base.z
	var v_max := lerpf(Reglages.VIT_MAX_ESPACE, Reglages.VIT_MAX_AIR, atmo)
	var but := avant * gaz * v_max
	if panne:
		# Moteurs éteints : on plane, sans pouvoir remonter.
		but = avant * 45.0
		but -= haut * (maxf(but.dot(haut), 0.0) + 5.0 + maxf(alt, 0.0) * 0.05)
	vit = vit.lerp(but, 1.0 - exp(-lerpf(0.7, 1.4, atmo) * dt))
	var portance := clampf(vit.dot(avant) / Reglages.VIT_PORTANCE, 0.0, 1.0)
	vit -= haut * relief.climat.pesanteur(haut) * pow(relief.rayon / pos.length(), 2.0) * (1.0 - portance) * dt
	roulis = lerpf(roulis, -manche.x * 0.75, 1.0 - exp(-4.0 * dt))
	assiette = lerpf(assiette, 0.0, 1.0 - exp(-4.0 * dt))


func _atterrissage(dt: float, haut: Vector3) -> void:
	_taux = _taux.lerp(Vector2(0.0, -manche.x * Reglages.LACET), 1.0 - exp(-5.0 * dt))
	var cible := _horizontale(haut, -base.z)
	base = Basis(base.get_rotation_quaternion().slerp(cible.get_rotation_quaternion(), 1.0 - exp(-2.5 * dt)))
	base = base.rotated(haut, _taux.y * dt)
	var vv := 0.0
	if gaz < 0.45:
		vv = -Reglages.VIT_DESCENTE * (0.45 - gaz) / 0.45
	elif gaz > 0.55:
		vv = Reglages.VIT_MONTEE * (gaz - 0.55) / 0.45
	if panne:
		vv = -(3.0 + clampf(alt_sol - 40.0, 0.0, 200.0) * 0.1)
	vv = maxf(vv, -(4.5 + maxf(alt_sol, 0.0) * 0.3))  # freine près du sol, sans tout faire
	vit = vit.lerp(cible.z * -manche.y * Reglages.VIT_TRANSLATION + haut * vv, 1.0 - exp(-1.6 * dt))
	roulis = lerpf(roulis, -manche.x * 0.15, 1.0 - exp(-4.0 * dt))
	assiette = lerpf(assiette, -manche.y * 0.18, 1.0 - exp(-3.0 * dt))


func _mesurer() -> void:
	alt = pos.length() - relief.rayon
	if alt > relief.haut + 300.0:
		alt_sol = alt - relief.hauteur(pos.normalized()) - Reglages.PIEDS.y
	else:
		alt_sol = alt - relief.sous(pos) - Reglages.PIEDS.y


## Points du sol sous les quatre pieds.
func _sous_les_pieds() -> PackedVector3Array:
	var t := PackedVector3Array()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := pos + base.x * s.x * Reglages.PIEDS.x + base.z * s.y * Reglages.PIEDS.z
		t.append(p.normalized() * (relief.rayon + relief.sous(p)))
	return t


static func _normale(sol: PackedVector3Array) -> Vector3:
	var n := (sol[1] - sol[3]).cross(sol[0] - sol[2]).normalized()
	return n if n.dot(sol[0]) > 0.0 else -n


func _poser(sol: PackedVector3Array) -> void:
	var n := _normale(sol)
	base = _horizontale(n, -base.z)
	pos = (sol[0] + sol[1] + sol[2] + sol[3]) * 0.25 + n * Reglages.PIEDS.y
	matiere = relief.matiere(pos)
	pos -= n * enfoncement()
	vit = Vector3.ZERO
	pose = true
	train = true
	gaz = 0.0
	roulis = 0.0
	assiette = 0.0


## Les pieds s'enfoncent plus que ceux d'un marcheur.
func enfoncement() -> float:
	return minf(float(Matiere.lire(matiere, "enfonce")) * 2.0, 0.6) if matiere >= 0 else 0.0


## Prix du décollage : s'arracher à un sol mou, collant ou aimanté coûte plus.
func effort() -> float:
	if matiere < 0:
		return 1.0
	return 1.0 + enfoncement() * 1.6 + (1.0 if matiere in [Matiere.MAGNETITE, Matiere.FERROFLUIDE] else 0.0) + (0.6 if matiere == Matiere.GOUDRON else 0.0)


func _toucher() -> void:
	var sol := _sous_les_pieds()
	var haut := pos.normalized()
	var creux := INF
	for p in sol:
		creux = minf(creux, (pos - p).dot(haut) - Reglages.PIEDS.y)
	if creux > 0.0:
		return
	var n := _normale(sol)
	var vn := -vit.dot(n)
	if relief.monde.liquide == Monde.LAVE and relief.fond_ici(pos) > 0.3:
		_rater(vn, true)
		return
	if vn < 0.0:
		pos += haut * -creux  # on s'éloigne déjà : simple correction
		return
	var vh := (vit + n * vn).length()
	var pente := n.angle_to(haut)
	var m := relief.matiere(pos)
	if m >= 0:
		vn *= lerpf(0.7, 1.0, float(Matiere.lire(m, "durete")))  # un sol mou amortit
		vh /= lerpf(0.6, 1.0, float(Matiere.lire(m, "adherence")))  # un sol glissant retient mal
	if not train:
		if vn < 6.0:
			pos += haut * -creux
			vit += n * (vn + 5.0)
			contact.emit("frotte", vn)
		else:
			_rater(vn)
	elif vn < Reglages.POSE_VN and vh < Reglages.POSE_VH and pente < Reglages.POSE_PENTE:
		_poser(sol)
		contact.emit("pose", vn)
	elif vn < Reglages.BRUTAL_VN and vh < Reglages.BRUTAL_VH and pente < Reglages.BRUTAL_PENTE:
		_poser(sol)
		contact.emit("brutal", vn)
	else:
		_rater(vn)


## Remet le vaisseau posé sur le plat le plus proche.
func ramener_au_sol() -> void:
	var d := relief.zone_plate(pos)
	pos = d * (relief.rayon + relief.hauteur_sol(d) + 5.0)
	base = _horizontale(d, -base.z)
	_poser(_sous_les_pieds())
	_mesurer()


## Pas encore de mort définitive, on repart en vol stationnaire au-dessus.
func _rater(vn: float, lave := false) -> void:
	# Sans carburant, on ne pourrait pas choisir un meilleur endroit : on le choisit ici.
	var haut := relief.zone_plate(pos) if panne or lave else pos.normalized()
	pos = haut * (relief.rayon + relief.sommet(haut) + 45.0)
	base = _horizontale(haut, -base.z)
	vit = Vector3.ZERO
	train = true
	gaz = 0.5
	_taux = Vector2.ZERO
	_mesurer()
	contact.emit("lave" if lave else "rate", vn)
