class_name Semis
extends RefCounted
## Emplacements du décor, tuile par tuile, à partir de la graine. Lecture seule : utilisable hors du fil principal.

const ROCHER := 0
const TOUFFE := 1
const ARBRE := 2
const TOUFFE_2 := 3
const ARBRE_2 := 4
const SORTES := 5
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
	# Tuiles plus petites sur les lunes.
	var pas := minf(22.0, relief.rayon * 0.0147)
	var n := ceili(portee / pas)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			if i * i + j * j <= n * n:
				t[cle(d + (a * i + b * j) * (pas / relief.rayon))] = true
	return t


## {"tampons": un PackedFloat32Array par sorte (12 + 4 valeurs par objet), "obstacles": PackedVector4Array}
static func tuile(relief: Relief, k: Vector3i) -> Dictionary:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash([relief.monde.graine, k])
	var tampons: Array[PackedFloat32Array] = []
	for i in SORTES:
		tampons.append(PackedFloat32Array())
	var obstacles := PackedVector4Array()
	var parts: Array = relief.monde.fiche("parts")
	var m := relief.monde
	var n := Reglages.DECOR_PAR_TUILE * pow(relief.rayon / 1500.0, 2.0)
	for i in int(n) + (1 if hasard.randf() < n - int(n) else 0):
		var u := (k.y + hasard.randf()) / COTE * 2.0 - 1.0
		var v := (k.z + hasard.randf()) / COTE * 2.0 - 1.0
		var tirage := hasard.randf()
		var grand := hasard.randf()
		var tour := hasard.randf() * TAU
		var nuance := hasard.randf()
		var d := Relief.direction(k.x, u, v)
		var h := relief.hauteur_sol(d, false)
		var pend := false  # sous une île, la tête en bas
		var ile := false
		if relief.structures:
			var bornes := relief.structures.bornes(d)
			if m.anomalie != Monde.INVERSEE:
				if bornes.y > h:
					continue
			elif bornes.y > -INF and nuance > 0.25:
				ile = nuance > 0.5
				pend = not ile
				h = bornes.y if ile else bornes.x
		if h < relief.mer + 0.6 and not (m.liquide == Monde.BANQUISE and tirage < 0.03):
			continue
		# Pente approchée : on saute les parois.
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := d.cross(t)
		var pente := Vector2(relief.hauteur((d + t * (2.0 / relief.rayon)).normalized()) - h, relief.hauteur((d + w * (2.0 / relief.rayon)).normalized()) - h).length() * 0.5
		if ile or pend:
			pente = 0.0
		if pente > 0.75:
			continue
		var sec := relief.teinte(d)
		var bosquet := smoothstep(0.35, 0.72, 1.0 - sec)
		var coin := relief.bosquet(d)
		var p_touffe: float = parts[TOUFFE] * m.densite
		var p_arbre: float = parts[ARBRE] * m.densite * bosquet
		var bizarre := relief.anomalie != null and relief.etrangete(d) > 0.35 + 0.3 * nuance
		var sorte := -1
		if pend:
			sorte = TOUFFE if tirage < 0.55 else (ARBRE if tirage < 0.70 else -1)
		elif h > relief.niveaux.w and not ile:
			sorte = ROCHER if tirage < parts[ROCHER] * 1.6 else -1
		elif tirage < parts[ROCHER]:
			sorte = ROCHER
		elif tirage < parts[ROCHER] + p_arbre and pente < 0.45:
			sorte = ARBRE if coin > 0.0 else ARBRE_2
		elif tirage < parts[ROCHER] + p_arbre + p_touffe:
			sorte = TOUFFE if coin + (nuance - 0.5) * 0.3 > 0.0 else TOUFFE_2
		if m.anomalie == Monde.INVERSEE and not pend and sorte == TOUFFE:
			sorte = TOUFFE_2  # les racines pendent, elles ne poussent pas au sol
		if sorte > ROCHER and m.vie > 0.1 and not pend:
			# Chaque plante a son climat : lisière en altitude, vers les pôles et vers la nuit.
			var froid := absf(relief.climat.moyenne(d) - maxf(minf(h, relief.niveaux.w), 0.0) * m.t_altitude - m.t_vie)
			if froid > 13.0 + 13.0 * grand or tirage > 0.9 - sec * 0.35:
				continue
		if m.anomalie != Monde.AUCUNE and m.anomalie != Monde.INVERSEE and sorte > ROCHER and m.force < 2:
			# Flore étrange dans les zones étranges seulement, ordinaire ailleurs.
			var arbre := sorte == ARBRE or sorte == ARBRE_2
			sorte = (ARBRE if arbre else TOUFFE) if bizarre else (ARBRE_2 if arbre else TOUFFE_2)
		if sorte < 0:
			continue
		var s := 1.0
		var enfonce := 0.0
		match sorte:
			ROCHER:
				s = 0.25 + 2.4 * pow(grand, 5.0)
				enfonce = 0.3 * s
			TOUFFE, TOUFFE_2:
				s = 0.6 + 0.8 * grand
			ARBRE, ARBRE_2:
				s = (0.7 + 1.0 * grand * grand) * m.taille_arbre
				if m.anomalie == Monde.FRACTALE and sorte == ARBRE:
					s *= 0.4 + 3.6 * pow(nuance, 5.0)  # de l'arbuste au géant, même forme
				enfonce = 0.25 * s
		var base := Basis(Quaternion(Vector3.UP, d)) * Basis(Vector3.UP, tour)
		if m.anomalie == Monde.MAGNETIQUE and sorte in [TOUFFE, ARBRE]:
			# Lames alignées sur le champ.
			var b0 := relief.anomalie.champ(d)
			var plat := b0 - d * b0.dot(d)
			if plat.length_squared() > 0.001:
				var y := (d + plat * 0.35).normalized()
				var x := y.cross(plat).normalized()
				base = Basis(x, y, x.cross(y))
		if pend:
			base = Basis(Quaternion(Vector3.UP, -d)) * Basis(Vector3.UP, tour)
			enfonce = -enfonce - 0.3
			s *= 2.2 if sorte == TOUFFE else 1.0
		elif m.anomalie == Monde.INVERSEE and sorte == ROCHER and (bizarre or m.force == 2) and nuance > 0.62:
			enfonce = -(2.5 + 60.0 * (nuance - 0.62))  # blocs suspendus
			s *= 1.5
		var o := d * (relief.rayon + h - enfonce)
		var b := base.scaled_local(Vector3(s, s * (0.75 + 0.5 * nuance), s))
		var c := 0.82 + 0.36 * nuance
		tampons[sorte].append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
			c, c * (0.92 + 0.16 * grand), c, 1.0])
		if pend or enfonce < -2.0:
			continue
		if sorte == ROCHER and s > 0.45:
			obstacles.append(Vector4(o.x, o.y, o.z, s * 0.9))
		elif sorte == ARBRE or sorte == ARBRE_2:
			obstacles.append(Vector4(o.x, o.y, o.z, 0.22 * s))
	return {"tampons": tampons, "obstacles": obstacles}
