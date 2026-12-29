class_name Marche
extends RefCounted
## Simulation de l'astronaute à pied, en coordonnées de la planète. Aucun affichage ici.

const RAYON_CORPS := 0.35

signal chute(vitesse: float)

var relief: Relief
var vol: Vol
var pos := Vector3.ZERO  # sous les pieds
var vit := Vector3.ZERO
var avant := Vector3.FORWARD  # direction du regard, à l'horizontale
var corps := Vector3.FORWARD  # direction du corps
var hausse := -0.12  # regard vers le haut ou le bas
var manche := Vector2.ZERO
var saut := false
var vent := Vector3.ZERO  # dérive due à la tempête
var au_sol := true
var immersion := 0.0  # 0 au sec, 1 jusqu'à la poitrine
var glisse := false
var matiere := 0  # sous les pieds ; -1 dans un liquide
var enfonce := 0.0  # mètres, pour l'affichage
var soleil := 1.0  # à renseigner : la pierre légère s'allège au jour
var _sonde := Vector3.ZERO


func _init(r: Relief, v: Vol) -> void:
	relief = r
	vol = v


## Place l'astronaute devant le vaisseau posé, un peu à gauche.
func sortir() -> void:
	# Devant à gauche, sauf si c'est le vide ou un mur.
	var d := vol.pos.normalized()
	var sol := relief.sous(vol.pos)
	for s: Vector2 in [Vector2(-2.6, -6.2), Vector2(2.6, -6.2), Vector2(-4.4, 0.0), Vector2(4.4, 0.0), Vector2(0.0, 6.0)]:
		var p := (vol.pos + vol.base.x * s.x + vol.base.z * s.y).normalized() * vol.pos.length()
		var h := relief.sous(p)
		if s.x == -2.6 or absf(h - sol) < 3.0:
			d = p.normalized()
			pos = d * (relief.rayon + h)
			if absf(h - sol) < 3.0 and not relief.bloque(pos, 1.8, 0.6):
				break
	vit = Vector3.ZERO
	avant = _plat(-vol.base.z, d)
	corps = avant
	hausse = -0.12
	manche = Vector2.ZERO
	saut = false
	au_sol = true
	glisse = false


func peut_monter() -> bool:
	return pos.distance_to(vol.pos) < Reglages.PORTEE_MONTER


func regarder(d: Vector2) -> void:
	avant = avant.rotated(pos.normalized(), -d.x)
	hausse = clampf(hausse - d.y, -1.1, 0.7)


static func _plat(v: Vector3, haut: Vector3) -> Vector3:
	return (v - haut * v.dot(haut)).normalized()


## Obstacles : Vector4(x, y, z, rayon), en coordonnées de planète.
func pas(dt: float, obstacles: PackedVector4Array) -> void:
	var haut := pos.normalized()
	avant = _plat(avant, haut)
	corps = _plat(corps, haut)
	var droite := avant.cross(haut)
	var force := minf(manche.length(), 1.0)
	var allure := Reglages.VIT_MARCHE * minf(force / 0.7, 1.0)
	if force > 0.7:
		allure = lerpf(Reglages.VIT_MARCHE, Reglages.VIT_COURSE, (force - 0.7) / 0.3)
	immersion = clampf(relief.fond_ici(pos) / 1.2, 0.0, 1.0) if au_sol else 0.0
	allure *= lerpf(1.0, Reglages.NAGE, immersion)
	if pos.distance_squared_to(_sonde) > 0.6:
		_sonde = pos
		matiere = relief.matiere(pos)
	var sol_ici := maxi(matiere, 0)
	var prise: float = Matiere.lire(sol_ici, "adherence") if matiere >= 0 else 1.0
	if matiere >= 0:
		allure *= float(Matiere.lire(sol_ici, "allure"))
	enfonce = move_toward(enfonce, float(Matiere.lire(sol_ici, "enfonce")) if au_sol and matiere >= 0 else 0.0, dt)
	var voulu := (avant * manche.y + droite * manche.x).normalized() * allure + vent
	var vv := vit.dot(haut)
	var vh := vit - haut * vv
	var n := _normale(haut, avant, droite)
	glisse = au_sol and n.angle_to(haut) > Reglages.PENTE_GLISSE * lerpf(0.5, 1.0, minf(prise * 1.3, 1.0))
	if glisse:
		var bas := _plat(n, haut)
		vh = vh.lerp(bas * Reglages.VIT_GLISSE + voulu * 0.25, 1.0 - exp(-3.0 * dt))
	else:
		vh = vh.lerp(voulu, 1.0 - exp((-11.0 * prise * prise - 0.35 if au_sol else -1.5) * dt))
	if au_sol:
		vv = 0.0
		if saut and not glisse and immersion < 0.6:
			vv = Reglages.VIT_SAUT * (float(Matiere.lire(sol_ici, "saut")) if matiere >= 0 else 1.0)
			if matiere == Matiere.LEGERE:
				vv *= lerpf(1.0, 1.75, soleil)  # trois fois plus haut en plein jour
			au_sol = false
	else:
		vv -= Reglages.GRAVITE_PIED * relief.climat.pesanteur(haut) / Reglages.GRAVITE * dt
	saut = false
	var place := pos
	pos += (vh + haut * vv) * dt
	_ecarter(obstacles)
	if relief.bloque(pos, 1.8, 0.6) and not relief.bloque(place, 1.8, 0.6):
		pos = place + haut * vv * dt  # mur : on s'arrête, on peut encore retomber
		vh = Vector3.ZERO
		if relief.bloque(pos, 1.8, 0.6):
			pos = place  # plafond
			vv = minf(vv, 0.0)
	var d := pos.normalized()
	var sol := relief.rayon + relief.sous(pos)
	var dessus := pos.length() - sol
	var tombait := not au_sol
	if dessus <= 0.0 or (au_sol and dessus < 0.35):
		pos = d * sol
		au_sol = true
		if tombait and vv < -4.0:
			var m := relief.matiere(pos)
			var choc := -vv * (float(Matiere.lire(m, "durete")) if m >= 0 else 0.6)
			# Sur un sol coupant, même une petite chute blesse.
			choc += 2.5 * float(Matiere.lire(m, "agressif")) if m in [Matiere.OBSIDIENNE, Matiere.VERRE, Matiere.CARBURE] else 0.0
			if choc > Reglages.CHUTE_SANS_MAL:
				chute.emit(choc)
		vv = 0.0
	else:
		au_sol = false
	vit = vh + haut * vv
	if vh.length() > 0.4:
		var cible := vh.normalized()
		var angle := corps.signed_angle_to(cible, haut)
		corps = corps.rotated(haut, angle * (1.0 - exp(-10.0 * dt)))


func _normale(haut: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var t := PackedVector3Array()
	for v: Vector3 in [a, b - a * 0.5, -b - a * 0.5]:
		var p := pos + v * 0.7 + haut * 0.3
		t.append(p.normalized() * (relief.rayon + relief.sous(p)))
	var n := (t[1] - t[0]).cross(t[2] - t[0]).normalized()
	return n if n.dot(haut) > 0.0 else -n


## Repousse hors du décor et du vaisseau.
func _ecarter(obstacles: PackedVector4Array) -> void:
	var haut := pos.normalized()
	for o in obstacles:
		var e := pos - Vector3(o.x, o.y, o.z)
		var h := e.dot(haut)
		if absf(h) > o.w + 1.0 or h > o.w * 0.8:
			continue
		e -= haut * h
		var l := e.length()
		var mini := o.w + RAYON_CORPS
		if l < mini:
			pos += (e / l if l > 0.001 else avant) * (mini - l)
	var p := vol.base.inverse() * (pos - vol.pos)
	if absf(p.y) < 3.5:
		var q := Vector2(p.x / 2.3, p.z / 4.9)
		var l := q.length()
		if l < 1.0 and l > 0.001:
			q /= l
			pos = vol.pos + vol.base * Vector3(q.x * 2.3, p.y, q.y * 4.9)
