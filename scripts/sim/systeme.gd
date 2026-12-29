class_name Systeme
extends RefCounted
## Un soleil et ses planètes. Le vol se calcule toujours dans le repère de la
## planète la plus proche, qui tourne avec elle : le sol y est immobile.

const UP := Vector3.UP

var graine := 0
var mondes: Array[Monde] = []
var depart := 0  # planète de départ, toujours habitable
var couleur := Color.WHITE  # lumière du soleil
var rayon_soleil := 1700.0
var bord := 60000.0


## Couleur, rayon, nom, luminosité (Soleil = 1), température, colères.
const ETOILES: Array = [
	[Color(1.0, 0.64, 0.44), 1250.0, "naine rouge", 0.30, 3300.0, 0.9], [Color(1.0, 0.82, 0.62), 1500.0, "étoile orange", 0.60, 4700.0, 0.3],
	[Color(1.0, 0.95, 0.86), 1800.0, "étoile jaune", 1.0, 5700.0, 0.15], [Color(0.96, 0.98, 1.0), 1900.0, "étoile blanche", 1.5, 7400.0, 0.1],
	[Color(0.72, 0.84, 1.0), 2400.0, "étoile bleue", 2.6, 10500.0, 0.12], [Color(1.0, 0.54, 0.36), 3300.0, "géante rouge", 2.4, 3600.0, 0.45],
]
const UNITE := 38000.0  # distance où une étoile de luminosité 1 éclaire comme le Soleil éclaire la Terre

var etoile: Array
var chimie := 0  # éléments dominants, hérités par toutes les planètes


func _init(g: int) -> void:
	graine = g
	var h := RandomNumberGenerator.new()
	h.seed = g
	etoile = ETOILES[h.randi() % ETOILES.size()]
	couleur = etoile[0]
	rayon_soleil = etoile[1] * h.randf_range(0.88, 1.12)
	var temperee := UNITE * sqrt(etoile[3])  # distance de la zone tempérée
	# Orbites et lunes d'abord : la physique découle de la distance.
	var a := maxf(maxf(14000.0, rayon_soleil * 6.5), temperee * h.randf_range(0.42, 0.68))
	var orbites: Array = []
	for k in h.randi_range(3, 6):
		var lune := h.randf() < 0.48
		if lune:
			a += 5500.0
		orbites.append([a, lune])
		a += (5500.0 if lune else 0.0) + h.randf_range(8000.0, 12500.0)
	bord = a + 6000.0
	var choisie := 0
	for k in orbites.size():
		if absf(log(orbites[k][0] / temperee)) < absf(log(orbites[choisie][0] / temperee)):
			choisie = k
	# Planètes étranges : tirage à part, au moins une, jamais celle du départ.
	var hx := RandomNumberGenerator.new()
	hx.seed = g ^ 0x0dd
	var etranges: Array[bool] = []
	for k in orbites.size():
		etranges.append(k != choisie and hx.randf() < Reglages.PART_ETRANGE)
	if not etranges.has(true):
		etranges[(choisie + 1 + hx.randi() % (orbites.size() - 1)) % orbites.size()] = true
	chimie = hx.rand_weighted(PackedFloat32Array(Matiere.PART_CHIMIES))
	var angle := h.randf() * TAU
	for k in orbites.size():
		var d: float = orbites[k][0]
		var s: float = etoile[3] * pow(UNITE / d, 2.0)
		# Près de l'étoile, les marées finissent par bloquer la rotation.
		var verrou := h.randf() < (0.7 if s > 0.75 else 0.1) if etoile[3] < 0.5 else (s > 2.4 and h.randf() < 0.45)
		var causes := {"eclairement": s, "chaleur_etoile": etoile[4], "verrou": verrou, "vivable": k == choisie, "etrange": etranges[k], "chimie": chimie}
		var annee: float = Reglages.ANNEE * pow(d / 20000.0, 1.5)
		if verrou:
			causes["jour"] = annee
		var m := Monde.new(causes, h.randi())
		m.orbite = d
		m.phase = angle
		m.annee = annee
		if k == choisie:
			depart = mondes.size()
		mondes.append(m)
		if orbites[k][1]:
			mondes.append(_lune(h, m, s, hx.randf() < Reglages.PART_ETRANGE * 0.7))
		angle += h.randf_range(0.7, 2.2) * (1.0 if h.randf() < 0.7 else -1.0)


## Une lune montre toujours la même face à sa planète, qui la pétrit et peut la faire fondre.
func _lune(h: RandomNumberGenerator, m: Monde, s: float, etrange: bool) -> Monde:
	var annee := h.randf_range(650.0, 1000.0)
	var petrie := clampf(m.gravite / Reglages.GRAVITE * m.rayon / 1500.0 * h.randf_range(0.0, 0.98), 0.0, 1.0)
	var l := Monde.new({"lune": true, "eclairement": s, "chaleur_etoile": etoile[4], "volcan": petrie, "etrange": etrange, "chimie": chimie, "jour": annee}, h.randi())
	l.parent = mondes.size() - 1
	l.orbite = m.rayon + h.randf_range(4600.0, 5400.0)
	l.phase = h.randf() * TAU
	l.annee = annee
	if l.liquide == Monde.LAVE:
		l.pourquoi = "Pétrie par sa planète jusqu'à fondre"
	if m.liquide in [Monde.EAU, Monde.ACIDE] and not m.verrou:
		m.marees = remap(l.rayon, 380.0, 680.0, 3.0, 8.0)
	m.anneau_bords = Vector2.ZERO
	return l


## Centre de la planète i, soleil en (0, 0, 0).
func position(i: int, t: float) -> Vector3:
	var m := mondes[i]
	var a := _angle(i, t)
	var p := Vector3(cos(a), 0.0, -sin(a)) * m.orbite
	return p if m.parent < 0 else p + position(m.parent, t)


func _angle(i: int, t: float) -> float:
	return mondes[i].phase + fmod(t / mondes[i].annee, 1.0) * TAU


## Orientation de la planète i : du repère de la planète vers celui du système.
func base(i: int, t: float) -> Basis:
	var m := mondes[i]
	if m.verrou or m.parent >= 0:
		return Basis(UP, _angle(i, t))  # une face toujours tournée vers l'astre central
	return m.axe * Basis(UP, m.tour + fmod(t / m.jour, 1.0) * TAU)


## Direction du soleil vue de la planète i, dans son repère.
func soleil(i: int, t: float) -> Vector3:
	return (base(i, t).inverse() * -position(i, t)).normalized()


## Planète j vue dans le repère de la planète i.
func vue(i: int, j: int, t: float) -> Transform3D:
	var b := base(i, t).inverse()
	return Transform3D(b * base(j, t), b * (position(j, t) - position(i, t)))


func centre_soleil(i: int, t: float) -> Vector3:
	return base(i, t).inverse() * -position(i, t)


## Matin sur la planète de départ, ou crépuscule sans fin si elle est verrouillée.
func lieu_depart() -> Vector3:
	return soleil(depart, 0.0).rotated(UP, -1.35 if mondes[depart].verrou else -0.95)


## Met à jour le climat de la planète i : soleil, éclipse, marée.
func situer_climat(i: int, c: Climat, t: float, eclipses: bool) -> void:
	c.soleil = soleil(i, t)
	c.chaud = c.soleil if mondes[i].verrou else c.soleil.rotated(UP, 0.35)
	c.occulteur = Vector4.ZERO
	if not eclipses:
		return
	var s := centre_soleil(i, t)
	c.flou = rayon_soleil / s.length()
	for j in mondes.size():
		if j == i:
			continue
		var p := vue(i, j, t).origin
		if mondes[j].parent == i:
			c.lune = p.normalized()
		var l := p.dot(c.soleil)
		if l > 0.0 and l < s.length() and (p - c.soleil * l).length() < mondes[i].rayon + mondes[j].rayon + l * c.flou:
			c.occulteur = Vector4(p.x, p.y, p.z, mondes[j].rayon)


## Dans l'espace, le vaisseau ne suit plus la rotation du sol. Renvoie l'angle appliqué autour de l'axe.
func devier(i: int, vol: Vol, dt: float) -> float:
	var a := -TAU / mondes[i].jour * dt * smoothstep(700.0, 2500.0, vol.alt)
	if a != 0.0:
		vol.pos = vol.pos.rotated(UP, a)
		vol.vit = vol.vit.rotated(UP, a)
		vol.base = vol.base.rotated(UP, a)
	return a


## Planète la plus proche de la surface ; on ne change que loin du sol et avec une marge.
func plus_proche(i: int, pos: Vector3, t: float) -> int:
	var ici := pos.length() - mondes[i].rayon
	if ici < mondes[i].rayon * 0.6 + 600.0:
		return i
	var choix := i
	var mieux := ici * 0.85
	for j in mondes.size():
		if j != i:
			var d := pos.distance_to(vue(i, j, t).origin) - mondes[j].rayon
			if d < mieux:
				mieux = d
				choix = j
	return choix


## Fait passer le vaisseau du repère i au repère j. Renvoie la rotation à appliquer à la caméra.
func changer_repere(i: int, j: int, vol: Vol, relief: Relief, t: float) -> Basis:
	var v := vue(i, j, t)
	var b := v.basis.inverse()
	vol.changer_planete(relief, b * (vol.pos - v.origin), b * vol.vit, b * vol.base)
	return b


## Met à jour la destination et les obstacles de la propulsion.
func guider(i: int, cible: int, vol: Vol, t: float) -> void:
	vol.but = Vector3.ZERO if cible == i else vue(i, cible, t).origin
	vol.arrivee = mondes[cible].rayon + Reglages.ARRIVEE
	var o := PackedVector4Array()
	var s := centre_soleil(i, t)
	o.append(Vector4(s.x, s.y, s.z, rayon_soleil * 2.2))
	for j in mondes.size():
		if j != cible:
			var c := Vector3.ZERO if j == i else vue(i, j, t).origin
			o.append(Vector4(c.x, c.y, c.z, mondes[j].rayon + 900.0))
	vol.obstacles = o


## Retient le vaisseau : ni dans le soleil, ni hors du système. "" si tout va bien.
func bornes(i: int, vol: Vol, t: float) -> String:
	var s := centre_soleil(i, t)
	var e := vol.pos - s
	var d := e.length()
	var n := e / d
	var v := vol.vit.dot(n)
	if d < rayon_soleil * 1.9:
		vol.vit += n * (maxf(-v, 0.0) + 120.0)
		return "Trop près du soleil"
	if d > bord and v > 0.0:
		vol.vit -= n * v * minf(1.0, (d - bord) / 1500.0)
		return "Bord du système"
	return ""
