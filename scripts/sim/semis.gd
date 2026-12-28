class_name Semis
extends RefCounted
## Emplacements du décor, tuile par tuile, à partir de la graine. Lecture seule : utilisable hors du fil principal.

const ROCHER := 0
const TOUFFE := 1
const ARBRE := 2
const COTE := 1 << Reglages.DECOR_NIVEAU


## Tuile qui contient la direction d.
static func cle(d: Vector3) -> Vector3i:
	var face := 0
	var mieux := -2.0
	for k in 6:
		var s: float = d.dot(Relief.FACES[k][0])
		if s > mieux:
			mieux = s
			face = k
	var u := atan(d.dot(Relief.FACES[face][1]) / mieux) * 4.0 / PI
	var v := atan(d.dot(Relief.FACES[face][2]) / mieux) * 4.0 / PI
	return Vector3i(face, clampi(int((u + 1.0) * 0.5 * COTE), 0, COTE - 1), clampi(int((v + 1.0) * 0.5 * COTE), 0, COTE - 1))


## Tuiles à moins de « portee » mètres de la direction d.
static func autour(relief: Relief, d: Vector3, portee: float) -> Dictionary:
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := d.cross(a)
	var t := {}
	var n := ceili(portee / 22.0)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			if i * i + j * j <= n * n:
				t[cle(d + (a * i + b * j) * (22.0 / relief.rayon))] = true
	return t


## {"tampons": un PackedFloat32Array par sorte (12 + 4 valeurs par objet), "obstacles": PackedVector4Array}
static func tuile(relief: Relief, k: Vector3i) -> Dictionary:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash([relief.monde.graine, k])
	var tampons: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var obstacles := PackedVector4Array()
	var parts: Array = relief.monde.fiche("parts")
	for i in Reglages.DECOR_PAR_TUILE:
		var u := (k.y + hasard.randf()) / COTE * 2.0 - 1.0
		var v := (k.z + hasard.randf()) / COTE * 2.0 - 1.0
		var tirage := hasard.randf()
		var grand := hasard.randf()
		var tour := hasard.randf() * TAU
		var nuance := hasard.randf()
		var d := Relief.direction(k.x, u, v)
		var h := relief.hauteur_sol(d)
		# Pente approchée : on saute les parois.
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := d.cross(t)
		var pente := Vector2(relief.hauteur((d + t * (2.0 / relief.rayon)).normalized()) - h, relief.hauteur((d + w * (2.0 / relief.rayon)).normalized()) - h).length() * 0.5
		if pente > 0.75:
			continue
		var bosquet := smoothstep(0.42, 0.75, relief.teinte(d))
		var sorte := -1
		if h > relief.haut * 0.3:
			sorte = ROCHER if tirage < parts[ROCHER] * 2.0 else -1
		elif tirage < parts[ROCHER]:
			sorte = ROCHER
		elif tirage < parts[ROCHER] + parts[TOUFFE]:
			sorte = TOUFFE
		elif tirage < parts[ROCHER] + parts[TOUFFE] + parts[ARBRE] * bosquet and pente < 0.4:
			sorte = ARBRE
		if sorte < 0:
			continue
		var s := 1.0
		var enfonce := 0.0
		match sorte:
			ROCHER:
				s = 0.25 + 2.4 * pow(grand, 5.0)
				enfonce = 0.3 * s
			TOUFFE:
				s = 0.6 + 0.8 * grand
			ARBRE:
				s = 0.7 + 1.1 * grand * grand
				enfonce = 0.25
		var base := Basis(Quaternion(Vector3.UP, d)) * Basis(Vector3.UP, tour)
		var o := d * (relief.rayon + h - enfonce)
		var b := base.scaled_local(Vector3(s, s * (0.75 + 0.5 * nuance), s))
		var c := 0.82 + 0.36 * nuance
		tampons[sorte].append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
			c, c * (0.92 + 0.16 * grand), c, 1.0])
		if sorte == ROCHER and s > 0.45:
			obstacles.append(Vector4(o.x, o.y, o.z, s * 0.9))
		elif sorte == ARBRE:
			obstacles.append(Vector4(o.x, o.y, o.z, 0.22 * s))
	return {"tampons": tampons, "obstacles": obstacles}
