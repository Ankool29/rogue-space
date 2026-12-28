extends SceneTree
## Vérification sans écran : scripts, forme de la planète, robot pilote.
## godot --headless --path . -s res://tools/verif.gd

const DEPART := Vector3(0.25, 0.35, 0.9)
var R := 1500.0
var echecs := 0
var dernier := ""


func ok(cond: bool, nom: String) -> void:
	print(("ok     " if cond else "ÉCHEC  ") + nom)
	if not cond:
		echecs += 1


func _initialize() -> void:
	for f in ["main", "reglages", "sim/monde", "sim/systeme", "sim/relief", "sim/vol", "sim/marche", "sim/semis", "sim/meteo", "sim/survie", "rendu/maille", "rendu/astronaute", "rendu/decor", "rendu/flore", "rendu/planete", "rendu/vaisseau", "interface/tableau"]:
		var s: GDScript = load("res://scripts/%s.gd" % f)
		ok(s != null and s.can_instantiate(), "script " + f)
	var systeme := Systeme.new(Reglages.GRAINE)
	var essai := Monde.new(Monde.TEMPEREE, 4)  # monde témoin : collines et montagnes, sans mer
	essai.forme = Monde.COLLINES
	essai.liquide = Monde.SEC
	essai.monts = 1.0
	essai._valeurs.erase("air_jour")
	essai._valeurs.erase("air_nuit")
	var relief := Relief.new(essai)
	R = relief.rayon
	_planete(relief)
	_raccords(relief)
	_robot(relief)
	_pieton(relief)
	_survie(relief)
	_univers()
	_voyage(systeme)
	print("RESULTAT echecs=%d" % echecs)
	quit(1 if echecs else 0)


func _planete(r: Relief) -> void:
	var bas := INF
	var sommet := -INF
	var plats := 0
	var n := 20000
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var a := i * 2.399963
		var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
		var h := r.hauteur(d)
		bas = minf(bas, h)
		sommet = maxf(sommet, h)
		if i % 10 == 0:
			var t := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized() * (4.0 / R)
			var u := d.cross(t)
			var p0 := d * (R + h)
			var pa := (d + t).normalized()
			var pb := (d + u).normalized()
			var nn := (pa * (R + r.hauteur(pa)) - p0).cross(pb * (R + r.hauteur(pb)) - p0).normalized()
			if absf(nn.dot(d)) > cos(Reglages.POSE_PENTE):
				plats += 1
	print("relief de %.0f à %.0f m, posable à %d %%" % [bas, sommet, plats * 1000 / n])
	ok(bas > r.bas and sommet < r.haut, "relief dans les bornes")
	ok(plats * 10.0 / n > 0.35, "assez de terrain posable")
	# Le sol de contact est bien celui affiché
	var pire := 0.0
	for i in 300:
		var d := Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized()
		pire = maxf(pire, absf(r.hauteur_sol(d) - r.hauteur(d)))
	ok(pire < 3.0, "sol de contact proche du relief (écart max %.2f m)" % pire)
	var t0 := Time.get_ticks_usec()
	for i in 10:
		r.morceau(0, 4, i, 3)
	print("un morceau : %.1f ms" % ((Time.get_ticks_usec() - t0) / 10000.0))


## Place d'un sommet telle que le shader la calcule.
func _shader(t: Dictionary, k: int, cam: Vector3) -> Vector3:
	var p: Vector3 = t.pts[k] + t.centre
	var e: PackedFloat32Array = t.ecart
	var portee := e[k * 4 + 3]
	var m := smoothstep(portee * 0.86, portee * 0.995, (p.normalized() * R).distance_to(cam))
	return p + Vector3(e[k * 4], e[k * 4 + 1], e[k * 4 + 2]) * m


## Choisit les morceaux comme Planete, puis mesure les écarts le long des bords.
func _raccords(r: Relief) -> void:
	var pire := 0.0
	var total := 0
	var compares := 0
	for essai: Vector3 in [Vector3(1, 0.98, 0.3), Vector3(0.25, 0.35, 0.9), Vector3(-0.99, 1, 1.01)]:
		var cam := essai.normalized() * (R + 60.0)
		var pl := Planete.new(r)
		pl._placer(cam, 0.0)
		for m in pl._racines:
			pl._recevoir(m, r.morceau(m.face, 0, 0, 0))
		var choisis: Dictionary = {}
		for tour in 9:
			choisis.clear()
			pl._demandes.clear()
			for m in pl._racines:
				pl._choisir(m, choisis)
			if pl._demandes.is_empty():
				break
			for m in pl._demandes:
				pl._recevoir(m, r.morceau(m.face, m.niveau, m.x, m.y))
		total = maxi(total, choisis.size())
		# Segments de bord de tous les morceaux ; chaque sommet doit tomber sur un segment voisin.
		var bords: Array = []
		for m: Planete.Morceau in choisis:
			var t := r.morceau(m.face, m.niveau, m.x, m.y)
			var pts := PackedVector3Array()
			for k in Relief.bord():
				pts.append(_shader(t, k, cam))
			bords.append([m, pts])
		for a: Array in bords:
			for b: Array in bords:
				if a[0] == b[0] or a[0].niveau < b[0].niveau:
					continue
				if a[0].centre.distance_to(b[0].centre) > (a[0].borne + b[0].borne) * 1.01:
					continue
				for i in range(0, a[1].size(), 3):
					var p: Vector3 = a[1][i]
					var h := p.normalized()
					var cote := INF
					var saut := 0.0
					for j in b[1].size():
						var q := Geometry3D.get_closest_point_to_segment(p, b[1][j], b[1][(j + 1) % b[1].size()])
						var v := q - p
						if v.length() < cote:
							cote = v.length()
							saut = cote
					# Ne garder que les vrais voisins (même bord vu du ciel)
					if cote < 6.0:
						var mm := false
						for j in b[1].size():
							var s0: Vector3 = b[1][j].normalized() * R
							var s1: Vector3 = b[1][(j + 1) % b[1].size()].normalized() * R
							var g := h * R
							if Geometry3D.get_closest_point_to_segment(g, s0, s1).distance_to(g) < 0.08:
								mm = true
								break
						if mm:
							compares += 1
							pire = maxf(pire, saut)
		pl.free()
	print("morceaux affichés au plus : %d" % total)
	print("sommets de bord comparés : %d" % compares)
	ok(compares > 1000 and pire < 0.25, "pas de trou entre morceaux (écart max %.3f m)" % pire)


func _robot(r: Relief) -> void:
	var v := Vol.new(r, r.zone_plate(DEPART))
	v.contact.connect(func(q: String, _n: float) -> void: dernier = q)
	var depart := v.pos
	var dt := 1.0 / 60.0
	for i in 120:
		v.pas(dt)
	ok(v.pose and v.pos == depart, "au repos, le vaisseau ne bouge pas")
	v.gaz = 0.9
	for i in 300:
		v.pas(dt)
	ok(not v.pose and v.alt_sol > 25.0, "décollage (%.0f m)" % v.alt_sol)
	v.basculer_train()
	v.gaz = 1.0
	var t := 0.0
	while v.alt < 1000.0 and t < 60.0:
		var f := -v.base.z
		v.manche.y = clampf((0.75 - f.dot(v.pos.normalized())) * 3.0, -1, 1)
		v.pas(dt)
		t += dt
	ok(v.alt >= 1000.0, "espace atteint en %.0f s" % t)
	# Redescend vers 350 m et fait le tour
	var angle := 0.0
	var avant := v.pos.normalized()
	t = 0.0
	var min_sol := INF
	while angle < TAU and t < 400.0:
		var h := v.pos.normalized()
		var f := -v.base.z
		var veut := clampf((350.0 - v.alt) / 500.0, -0.45, 0.45)
		v.manche.y = clampf((veut - f.dot(h)) * 3.0, -1, 1)
		v.pas(dt)
		angle += avant.angle_to(h)
		avant = h
		min_sol = minf(min_sol, v.alt_sol)
		t += dt
	ok(angle >= TAU and min_sol > 0.0, "tour de la planète en %.0f s, à %.0f m du départ" % [t, v.pos.distance_to(depart)])
	# Atterrissage : ralentir, descendre doucement
	v.basculer_train()
	v.manche = Vector2.ZERO
	dernier = ""
	t = 0.0
	while not v.pose and dernier == "" and t < 200.0:
		v.gaz = 0.05 if v.alt_sol > 60.0 else (0.25 if v.alt_sol > 12.0 else 0.36)
		v.pas(dt)
		t += dt
	print("       atterrissage : %s en %.0f s" % [dernier, t])
	ok(dernier != "", "le vaisseau touche le sol")
	# Descente à fond en plaine : doit être brutale, pas mortelle
	var w := Vol.new(r, r.zone_plate(DEPART))
	w.contact.connect(func(q: String, _n: float) -> void: dernier = q)
	w.gaz = 1.0
	for i in 400:
		w.pas(dt)
	dernier = ""
	w.gaz = 0.0
	for i in 1200:
		w.pas(dt)
		if dernier != "":
			break
	ok(dernier == "brutal", "descente à fond : " + dernier)
	# Piqué moteur à fond
	w = Vol.new(r, r.zone_plate(DEPART))
	w.contact.connect(func(q: String, _n: float) -> void: dernier = q)
	w.gaz = 1.0
	for i in 1200:
		w.pas(dt)
	w.basculer_train()
	w.gaz = 1.0
	w.manche.y = -1.0
	dernier = ""
	for i in 1200:
		if -w.base.z.dot(w.pos.normalized()) < -0.9:
			w.manche.y = 0.0
		w.pas(dt)
		if dernier != "":
			break
	ok(dernier == "rate", "piqué à fond : " + dernier)
	ok(w.pos.is_finite() and w.alt_sol > -1.0, "position saine après un choc")


func _pieton(r: Relief) -> void:
	var dt := 1.0 / 60.0
	var v := Vol.new(r, r.zone_plate(DEPART))
	var m := Marche.new(r, v)
	m.sortir()
	var vide := PackedVector4Array()
	ok(m.peut_monter(), "à côté du vaisseau en sortant")
	# Marcher droit dans le vaisseau : on doit rester dehors
	m.avant = Marche._plat(v.pos - m.pos, m.pos.normalized())
	m.manche = Vector2(0, 1)
	for i in 200:
		m.pas(dt, vide)
		var p := v.base.inverse() * (m.pos - v.pos)
		if Vector2(p.x / 2.3, p.z / 4.9).length() < 0.95:
			ok(false, "traverse le vaisseau")
			break
	# Saut
	m.sortir()
	m.saut = true
	var sommet := 0.0
	var duree := 0.0
	var base := m.pos.length()
	for i in 240:
		m.pas(dt, vide)
		sommet = maxf(sommet, m.pos.length() - base)
		if m.au_sol:
			break
		duree += dt
	ok(m.au_sol and sommet > 1.0 and sommet < 2.5, "saut de %.1f m en %.1f s" % [sommet, duree])
	# Obstacle devant : on le contourne ou on s'arrête, sans entrer dedans
	m.sortir()
	m.avant = -v.base.x
	var o := m.pos + m.avant * 8.0
	var obst := PackedVector4Array([Vector4(o.x, o.y, o.z, 1.5)])
	m.manche = Vector2(0, 1)
	var pres := INF
	for i in 240:
		m.pas(dt, obst)
		pres = minf(pres, m.pos.distance_to(o))
	ok(pres > 1.5, "un rocher arrête le joueur (%.2f m)" % pres)
	# Longue course : jamais sous le sol, vitesse correcte
	m.sortir()
	m.avant = -v.base.x
	var depart := m.pos
	var sous := 0.0
	var glissades := 0
	for i in 60 * 90:
		m.manche = Vector2(0, 1)
		m.pas(dt, vide)
		sous = minf(sous, m.pos.length() - r.rayon - r.hauteur_sol(m.pos.normalized()))
		if m.glisse:
			glissades += 1
	ok(sous > -0.01 and m.pos.is_finite(), "course de 90 s, %.0f m plus loin, %d %% en glissade" % [m.pos.distance_to(depart), glissades * 100 / 5400])
	# Pente raide : on glisse vers le bas sans rien toucher
	var raide := Vector3.ZERO
	for i in 40000:
		var y := 1.0 - 2.0 * (i + 0.5) / 40000
		var d := Vector3(cos(i * 2.399963) * sqrt(1 - y * y), y, sin(i * 2.399963) * sqrt(1 - y * y))
		m.pos = d * (r.rayon + r.hauteur_sol(d))
		m.avant = Marche._plat(Vector3(0.3, 0.8, 0.5), d)
		if m._normale(d, m.avant, m.avant.cross(d)).angle_to(d) > Reglages.PENTE_GLISSE + 0.1:
			raide = d
			break
	m.vit = Vector3.ZERO
	m.au_sol = true
	m.manche = Vector2.ZERO
	var h0 := m.pos.length()
	for i in 90:
		m.pas(dt, vide)
	ok(raide != Vector3.ZERO and m.pos.length() < h0 - 1.0, "glisse sur une pente raide (%.1f m plus bas)" % (h0 - m.pos.length()))
	# Décor
	var d0 := v.pos.normalized()
	var t := Time.get_ticks_usec()
	var cles := Semis.autour(r, d0, Reglages.DECOR_PORTEE)
	var t1 := Time.get_ticks_usec()
	var total := 0
	for k: Vector3i in cles:
		for b: PackedFloat32Array in Semis.tuile(r, k).tampons:
			total += b.size() / 16
	print("décor : %d objets sur %d tuiles, choix %.1f ms, calcul %.1f ms" % [total, cles.size(), (t1 - t) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
	ok(total > 500, "décor présent")
	ok(Semis.tuile(r, Semis.cle(d0)).tampons == Semis.tuile(r, Semis.cle(d0)).tampons, "décor identique pour une même graine")


func _survie(r: Relief) -> void:
	var dt := 1.0 / 30.0
	var v := Vol.new(r, r.zone_plate(DEPART))
	var duree := func(effort: float, jour: float, alt: float, tempete: float) -> Array:
		var s := Survie.new()
		var fin := [""]
		s.evanoui.connect(func(c: String) -> void: fin[0] = c)
		var t := 0.0
		while fin[0] == "" and t < 900.0:
			s.pas(dt, true, effort, v, jour, alt, tempete)
			t += dt
		return [t, fin[0]]
	for cas: Array in [["plaine de jour, en marchant", 0.5, 1.0, 0.0, 0.0, 230, 270], ["en courant", 1.0, 1.0, 0.0, 0.0, 120, 150],
			["montagne", 0.5, 1.0, 150.0, 0.0, 220, 270], ["nuit", 0.5, 0.0, 0.0, 0.0, 80, 130], ["tempête de jour", 0.5, 1.0, 0.0, 1.0, 150, 230],
			["tempête de nuit", 0.5, 0.0, 0.0, 1.0, 45, 90]]:
		var x: Array = duree.call(cas[1], cas[2], cas[3], cas[4])
		ok(x[0] > cas[5] and x[0] < cas[6], "survie %s : %.0f s (%s)" % [cas[0], x[0], x[1]])
	# Vol jusqu'à la panne, puis descente en planant et recharge au sol
	var s := Survie.new()
	v.decollage.connect(s.decoller)
	v.gaz = 0.9
	var t := 0.0
	var pannes := 0.0
	var res := [""]
	v.contact.connect(func(q: String, _n: float) -> void: res[0] = q)
	while t < 1500.0:
		if t > 6.0 and pannes == 0.0:
			if v.train:
				v.basculer_train()
			v.gaz = 0.8
			v.manche.y = clampf((clampf((320.0 - v.alt) / 500.0, -0.4, 0.4) + v.base.z.dot(v.pos.normalized())) * 3.0, -1, 1)
		if v.panne and pannes == 0.0:
			pannes = t
			res[0] = ""
			v.manche = Vector2.ZERO
		if pannes > 0.0 and v.alt_sol < 150.0 and not v.train:
			v.basculer_train()
			v.gaz = 1.0
		v.pas(dt)
		s.pas(dt, false, 0.0, v, 0.0, v.alt, 0.0)
		if v.pose and pannes > 0.0:
			break
		t += dt
	ok(pannes > 450.0 and pannes < 700.0, "panne sèche après %.0f s de vol" % pannes)
	ok(v.pose and res[0] in ["pose", "brutal"], "atterrissage sans moteur : %s, %.0f s plus tard" % [res[0], t - pannes])
	v.gaz = 1.0
	t = 0.0
	while v.pose and t < 200.0:
		v.pas(dt)
		s.pas(dt, false, 0.0, v, 0.0, v.alt, 0.0)
		t += dt
	ok(t > 5.0 and t < 40.0, "secours de nuit : redécolle après %.0f s" % t)
	# Météo
	var m := Meteo.new(7)
	var vus := {}
	var instants := [0.0, 0.0]
	m.annonce.connect(func() -> void: vus["annonce"] = instants[0])
	m.debut.connect(func() -> void: vus["debut"] = instants[0])
	m.fin.connect(func() -> void: vus["fin"] = instants[0])
	while instants[0] < 500.0 and not vus.has("fin"):
		m.pas(dt)
		instants[0] += dt
		instants[1] = maxf(instants[1], m.force)
	ok(vus.size() == 3 and absf(vus.debut - vus.annonce - 40.0) < 1.0 and is_equal_approx(instants[1], m.intensite()), "tempête : %s" % vus)
	var tirages := [0, 0, 0]
	for i in 3000:
		m._tirer()
		tirages[m.sorte] += 1
	ok(tirages[0] > tirages[1] and tirages[1] > tirages[2] and tirages[2] > 400, "intensités tirées : %s" % [tirages])
	ok(m.locale(900.0) == 0.0, "pas de tempête dans l'espace")
	# Grosse chute
	var p := Marche.new(r, Vol.new(r, r.zone_plate(DEPART)))
	p.sortir()
	var chocs := []
	p.chute.connect(func(x: float) -> void: chocs.append(x))
	for h: float in [4.0, 15.0]:
		p.pos += p.pos.normalized() * h
		p.au_sol = false
		p.vit = Vector3.ZERO
		for i in 200:
			p.pas(dt, PackedVector4Array())
	ok(chocs.size() == 1, "chute de 4 m sans mal, de 15 m avec (%s m/s)" % [chocs])


func _univers() -> void:
	var nombres := {}
	var bons := true
	var ecart := INF
	var signatures := {}
	var total := 0
	var lunes := 0
	var anneaux := 0
	for g in 80:
		var s := Systeme.new(g * 7919 + 1)
		var types := {}
		var n := 0
		for m in s.mondes:
			if m.parent < 0:
				n += 1
				if types.has(m.type):
					bons = false
				types[m.type] = true
			else:
				lunes += 1
			anneaux += 1 if m.anneau_bords != Vector2.ZERO else 0
			total += 1
			var teinte := Color(m.sol[1].x, m.sol[1].y, m.sol[1].z)
			var ciel: Vector3 = m.fiche("beta") * 270.0
			signatures[[m.type, m.forme, int(teinte.h * 8.0), int(Color(ciel.x, ciel.y, ciel.z).h * 6.0), m.flore[2]]] = true
		nombres[n] = nombres.get(n, 0) + 1
		if not s.mondes[s.depart].type in Monde.HABITABLES or s.mondes[s.depart].parent >= 0:
			bons = false
		for t in range(0, 7200, 600):
			for i in s.mondes.size():
				for j in i:
					ecart = minf(ecart, s.position(i, t).distance_to(s.position(j, t)) - s.mondes[i].rayon - s.mondes[j].rayon)
	ok(bons and nombres.size() == 4, "80 univers : nombre de planètes %s, %d lunes, %d anneaux, jamais deux fois le même type" % [nombres, lunes, anneaux])
	ok(signatures.size() > total * 0.75, "%d planètes, %d apparences différentes" % [total, signatures.size()])
	ok(ecart > 3000.0, "astres jamais trop proches (%.0f m)" % ecart)
	# Chaque forme de relief, chaque type
	for f in Monde.FORMES.size():
		var pires := 100
		var hmax := 0.0
		for g in 4:
			var m := Monde.new([0, 2, 1, 6][g], 1000 + g * 77, g == 3)
			m.forme = f
			var x := _mesure(Relief.new(m))
			pires = mini(pires, x[0])
			hmax = maxf(hmax, x[1])
			if x[2] > 3:
				ok(false, "%s : relief hors bornes" % Monde.FORMES[f])
		ok(pires >= 14, "forme %s : posable à %d %% au moins, jusqu'à %.0f m" % [Monde.FORMES[f], pires, hmax])
	for t in Monde.TYPES.size():
		var secs := 0
		for g in 6:
			var r := Relief.new(Monde.new(t, 50 + g * 31))
			var d := r.zone_plate(Vector3(0.3 * g - 1.0, 0.4, 0.8))
			secs += 1 if r.profondeur(d) == 0.0 else 0
		ok(secs == 6, "type %s : on trouve toujours un sol sec" % Monde.TYPES[t].nom)
	# Liquides
	for t: int in [Monde.OCEANIQUE, Monde.TOXIQUE, Monde.VOLCANIQUE]:
		var r := Relief.new(Monde.new(t, 9))
		var d := Vector3.ZERO
		for i in 20000:
			d = Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized()
			if r.profondeur(d) > 6.0:
				break
		var v := Vol.new(r, d)
		var m := Marche.new(r, v)
		m.sortir()
		m.pos = d * (r.rayon + r.hauteur_sol(d))
		var s := Survie.new()
		var fin := [""]
		s.evanoui.connect(func(c: String) -> void: fin[0] = c)
		var x := 0.0
		while fin[0] == "" and x < 200.0:
			m.pas(0.05, PackedVector4Array())
			s.immersion = m.immersion
			s.pas(0.05, true, 0.0, v, 1.0, 5.0, 0.0)
			x += 0.05
		ok(fin[0] != "" and x < 100.0, "dans le liquide, %s : %.0f s (%s)" % [Monde.TYPES[t].nom, x, fin[0]])


## Part posable (%), hauteur maximale, points hors bornes.
func _mesure(r: Relief) -> Array:
	var plats := 0
	var hors := 0
	var hmax := 0.0
	for i in 2000:
		var y := 1.0 - 2.0 * (i + 0.5) / 2000
		var d := Vector3(cos(i * 2.4) * sqrt(1 - y * y), y, sin(i * 2.4) * sqrt(1 - y * y))
		var h := r.hauteur(d)
		hmax = maxf(hmax, h)
		if h < r.bas or h > r.haut:
			hors += 1
		var a := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized() * (4.0 / r.rayon)
		if Vector2(r.hauteur((d + a).normalized()) - h, r.hauteur((d + d.cross(a)).normalized()) - h).length() / 4.0 < tan(Reglages.POSE_PENTE):
			plats += 1
	return [plats / 20, hmax, hors]


	# Durée de survie à pied, au calme
	for t in Monde.TYPES.size():
		var v := Vol.new(Relief.new(Monde.new(t, 5)), DEPART)
		var l := []
		for jour: float in [1.0, 0.0]:
			var s := Survie.new()
			var fin := [""]
			s.evanoui.connect(func(c: String) -> void: fin[0] = c)
			var x := 0.0
			while fin[0] == "" and x < 900.0:
				s.pas(0.1, true, 0.4, v, jour, 5.0, 0.0)
				x += 0.1
			l.append("%d s (%s)" % [x, fin[0]])
		print("       à pied, %s : jour %s, nuit %s" % [Monde.TYPES[t].nom, l[0], l[1]])


## Voyages réels, avec changements de repère, comme dans le jeu.
func _voyage(s: Systeme) -> void:
	var dt := 1.0 / 60.0
	for g: int in [Reglages.GRAINE, 11, 12, 13]:
		s = Systeme.new(g)
		var reliefs: Array[Relief] = []
		for m in s.mondes:
			reliefs.append(Relief.new(m))
		var ici := s.depart
		var v := Vol.new(reliefs[ici], reliefs[ici].zone_plate(s.lieu_depart()))
		ok(s.lieu_depart().dot(s.soleil(ici, 0.0)) > 0.4, "univers %d, %d planètes : départ de jour" % [g, s.mondes.size()])
		var t := 0.0
		for cible in s.mondes.size():
			if cible == ici:
				continue
			v.pose = false
			v.train = false
			var h := v.pos.normalized()
			v.pos = h * (s.mondes[ici].rayon + 1000.0)
			v._mesurer()
			s.guider(ici, cible, v, t)
			var loin := v.but.length()
			v.propulser(true)
			var duree := 0.0
			var pres := INF
			var saut := 0.0
			var pmax := 0.0
			while v.propulsion and duree < 200.0:
				v.pas(dt)
				s.devier(ici, v, dt)
				var j := s.plus_proche(ici, v.pos, t)
				if j != ici:
					var ps := s.base(ici, t) * v.pos + s.position(ici, t)
					var av := s.base(ici, t) * -v.base.z
					s.changer_repere(ici, j, v, reliefs[j], t)
					ici = j
					saut = maxf(saut, ps.distance_to(s.base(ici, t) * v.pos + s.position(ici, t)))
					saut = maxf(saut, av.distance_to(s.base(ici, t) * -v.base.z) * 100.0)
				s.bornes(ici, v, t)
				s.guider(ici, cible, v, t)
				pres = minf(pres, v.pos.distance_to(s.centre_soleil(ici, t)) - s.rayon_soleil)
				pres = minf(pres, v.alt)
				pmax = maxf(pmax, v.vit.length())
				t += dt
				duree += dt
			ok(ici == cible and duree < 80.0 and pres > 300.0 and saut < 0.5 and absf(v.alt - Reglages.ARRIVEE) < 450.0,
				"  vers %s (%s), %.0f km : %.0f s, au plus près d'un astre %.0f m, raccord %.3f m" % [s.mondes[cible].nom, s.mondes[cible].fiche("nom"), loin / 1000.0, duree, pres, saut])
			var bas := v.alt_sol
			for i in 1200:
				v.pas(dt)
				bas = minf(bas, v.alt_sol)
			if bas < 250.0:
				ok(false, "  arrivée trop basse : %.0f m du sol" % bas)
