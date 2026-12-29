class_name Climat
extends RefCounted
## Température locale d'une planète et ce qui en dépend : gel, dégel, éclipses, marées.
## Les mêmes formules sont dans shaders/relief.gdshader : les changer ensemble.

const SUBSTELLAIRE := Vector3(-1, 0, 0)  # face au soleil d'une planète verrouillée

var m: Monde
var soleil := Vector3.UP  # directions dans le repère de la planète
var chaud := Vector3.UP  # soleil « en retard » : il fait plus chaud l'après-midi
var occulteur := Vector4.ZERO  # astre devant le soleil : centre et rayon
var flou := 0.05  # rayon apparent du soleil (tangente)
var lune := Vector3.ZERO  # direction de l'astre qui fait les marées


func _init(monde: Monde) -> void:
	m = monde


## Moyenne sur une journée : seule fonction utilisable hors du fil principal.
func moyenne(d: Vector3) -> float:
	return m.t_moyenne + m.t_latitude * (0.5 - 1.5 * d.y * d.y) + m.t_verrou * d.dot(SUBSTELLAIRE)


## Vent dominant : le long des parallèles, ou de la face froide vers la face chaude.
func vent(d: Vector3) -> Vector3:
	var v := SUBSTELLAIRE - d * d.dot(SUBSTELLAIRE) if m.verrou else Vector3.UP.cross(d)
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.ZERO


## Part du soleil cachée, vue du point p (coordonnées de planète).
func eclipse(p: Vector3) -> float:
	if occulteur.w <= 0.0:
		return 0.0
	var c := Vector3(occulteur.x, occulteur.y, occulteur.z) - p
	var l := c.dot(soleil)
	if l <= 0.0:
		return 0.0
	var w := l * flou
	var e := (c - soleil * l).length()
	return (1.0 - smoothstep(maxf(occulteur.w - w, 0.0), occulteur.w + w, e)) * minf(1.0, pow(occulteur.w / w, 2.0))


func _soleil_recu(d: Vector3) -> float:
	return smoothstep(-0.2, 0.75, d.dot(chaud))


func _ombre_froide(ecl: float) -> float:
	return ecl * (m.t_jour + m.t_verrou) * 0.5


## Température de la surface du sol : chaque matière suit le soleil à sa façon.
func surface(d: Vector3, alt: float, matiere: int) -> float:
	var ombre := eclipse(d * m.rayon)
	var tard := smoothstep(-0.2, 0.75, d.dot(chaud.rotated(Vector3.UP, 0.55)))
	var t := Matiere.surface(matiere, moyenne(d) - maxf(alt, 0.0) * m.t_altitude, m.t_jour, _soleil_recu(d) * (1.0 - ombre), tard, 1.0 - smoothstep(-0.1, 0.15, d.dot(soleil)))
	return clampf(t, -190.0, 190.0)


## Air au point d, à l'altitude alt.
func air(d: Vector3, alt: float, tempete := 0.0) -> float:
	var t := moyenne(d) + m.t_jour * (_soleil_recu(d) - 0.65) - _ombre_froide(eclipse(d * m.rayon))
	t -= maxf(alt, 0.0) * m.t_altitude + tempete * Reglages.AIR_TEMPETE
	# Extrêmes resserrés pour rester jouable.
	if t > 55.0:
		t = 55.0 + (t - 55.0) * 0.35
	elif t < -60.0:
		t = -60.0 + (t + 60.0) * 0.5
	return t


## Surface du liquide : elle suit l'air avec beaucoup d'inertie.
func mer(d: Vector3) -> float:
	return moyenne(d) + 0.5 * m.t_jour * (_soleil_recu(d) - 0.65) - _ombre_froide(eclipse(d * m.rayon)) * 0.8


## 0 liquide, 1 pris en glace ou en croûte.
func solide(d: Vector3) -> float:
	if m.liquide == Monde.BANQUISE:
		return 1.0
	return 1.0 - smoothstep(m.gel - 1.5, m.gel + 1.5, mer(d))


## Baisse du niveau de la mer au point d : nulle sous la lune et à l'opposé.
func baisse(d: Vector3) -> float:
	if m.marees <= 0.0:
		return 0.0
	var c := d.dot(lune)
	return m.marees * (1.0 - c * c)


## Pesanteur au sol, réduite à l'équateur par la rotation.
func pesanteur(d: Vector3) -> float:
	return m.gravite * (1.0 - m.legerete * (1.0 - d.y * d.y))
