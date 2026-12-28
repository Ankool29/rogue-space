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


## Couleur de la lumière, rayon, nom.
const ETOILES: Array = [
	[Color(1.0, 0.64, 0.44), 1250.0, "naine rouge"], [Color(1.0, 0.82, 0.62), 1500.0, "étoile orange"],
	[Color(1.0, 0.95, 0.86), 1800.0, "étoile jaune"], [Color(0.96, 0.98, 1.0), 1900.0, "étoile blanche"],
	[Color(0.72, 0.84, 1.0), 2400.0, "étoile bleue"], [Color(1.0, 0.54, 0.36), 3300.0, "géante rouge"],
]


func _init(g: int) -> void:
	graine = g
	var h := RandomNumberGenerator.new()
	h.seed = g
	var e: Array = ETOILES[h.randi() % ETOILES.size()]
	couleur = e[0]
	rayon_soleil = e[1] * h.randf_range(0.88, 1.12)
	# Du plus chaud au plus froid, sans deux fois le même type.
	var n := h.randi_range(3, 6)
	var chauds := h.randi_range(1, 2) if n > 4 else 1
	var froids := h.randi_range(1, 2) if n > 4 else 1
	var types: Array = []
	var debut: int = Monde.HABITABLES[h.randi() % Monde.HABITABLES.size()]
	var pris := [debut]
	types.append_array(_tirer(h, [Monde.DESERTIQUE, Monde.VOLCANIQUE, Monde.MORTE], chauds, pris))
	var milieu := _tirer(h, [Monde.TEMPEREE, Monde.OCEANIQUE, Monde.LUXURIANTE, Monde.TOXIQUE, Monde.CRISTALLINE], n - chauds - froids - 1, pris)
	milieu.insert(h.randi() % (milieu.size() + 1), debut)
	types.append_array(milieu)
	types.append_array(_tirer(h, [Monde.GLACEE, Monde.MORTE, Monde.CRISTALLINE, Monde.TOXIQUE], froids, pris))
	var a := maxf(h.randf_range(14000.0, 18000.0), rayon_soleil * 6.5)
	var angle := h.randf() * TAU
	for t: int in types:
		var m := Monde.new(t, h.randi())
		var lune := h.randf() < 0.45 and m.anneau_bords == Vector2.ZERO
		if lune:
			a += 5500.0
		m.orbite = a
		m.phase = angle
		m.annee = Reglages.ANNEE * pow(a / 20000.0, 1.5)
		if t == debut:
			depart = mondes.size()
		mondes.append(m)
		if lune:
			var l := Monde.new([Monde.MORTE, Monde.MORTE, Monde.GLACEE, Monde.CRISTALLINE, Monde.VOLCANIQUE][h.randi() % 5], h.randi(), true)
			l.parent = mondes.size() - 1
			l.orbite = m.rayon + h.randf_range(4600.0, 5400.0)
			l.phase = h.randf() * TAU
			l.annee = h.randf_range(650.0, 1000.0)
			mondes.append(l)
			a += 5500.0
		a += h.randf_range(8000.0, 12000.0)
		angle += h.randf_range(0.7, 2.2) * (1.0 if h.randf() < 0.7 else -1.0)
	bord = a + 6000.0


static func _tirer(h: RandomNumberGenerator, choix: Array, n: int, pris: Array) -> Array:
	var libres := choix.filter(func(t: int) -> bool: return not pris.has(t))
	var r: Array = []
	for i in mini(n, libres.size()):
		var t: int = libres.pop_at(h.randi() % libres.size())
		pris.append(t)
		r.append(t)
	return r


## Centre de la planète i, soleil en (0, 0, 0).
func position(i: int, t: float) -> Vector3:
	var m := mondes[i]
	var a := m.phase + fmod(t / m.annee, 1.0) * TAU
	var p := Vector3(cos(a), 0.0, -sin(a)) * m.orbite
	return p if m.parent < 0 else p + position(m.parent, t)


## Orientation de la planète i : du repère de la planète vers celui du système.
func base(i: int, t: float) -> Basis:
	var m := mondes[i]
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


## Matin sur la planète de départ.
func lieu_depart() -> Vector3:
	return soleil(depart, 0.0).rotated(UP, -0.95)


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
