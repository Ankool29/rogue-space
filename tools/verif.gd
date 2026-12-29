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
	for f in ["main", "reglages", "sim/matiere", "sim/monde", "sim/alveoles", "sim/structures", "sim/anomalie", "sim/systeme", "sim/relief", "sim/vol", "sim/marche", "sim/semis", "sim/meteo", "sim/climat", "sim/eruption", "sim/survie", "rendu/maille", "rendu/astronaute", "rendu/decor", "rendu/flore", "rendu/planete", "rendu/vaisseau", "interface/tableau", "interface/sonde"]:
		var s: GDScript = load("res://scripts/%s.gd" % f)
		ok(s != null and s.can_instantiate(), "script " + f)
	var systeme := Systeme.new(Reglages.GRAINE)
	var essai := Monde.new({"vivable": true, "rayon": 1500.0, "gravite": 14.0, "eau": 0.6, "volcan": 0.1, "jour": 600.0}, 4)  # monde témoin, sans mer
	essai.forme = Monde.COLLINES
	essai.liquide = Monde.SEC
	essai.monts = 1.0
	essai.amplitude = 1.0
	essai._valeurs["souffle"] = 1.0
	var relief := Relief.new(essai)
	R = relief.rayon
	_planete(relief)
	_raccords(relief)
	_robot(relief)
	_pieton(relief)
	_survie(relief)
	_univers()
	_voyage(systeme)
	_anomalies()
	_matieres()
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
			s.temperature = lerpf(-45.0, 18.0, jour) - alt * 0.2 - tempete * 40.0
			s.pas(dt, true, effort, v, jour, tempete)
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
		s.pas(dt, false, 0.0, v, 0.0, 0.0)
		if v.pose and pannes > 0.0:
			break
		t += dt
	ok(pannes > 450.0 and pannes < 700.0, "panne sèche après %.0f s de vol" % pannes)
	ok(v.pose and res[0] in ["pose", "brutal"], "atterrissage sans moteur : %s, %.0f s plus tard" % [res[0], t - pannes])
	v.gaz = 1.0
	t = 0.0
	while v.pose and t < 200.0:
		v.pas(dt)
		s.pas(dt, false, 0.0, v, 0.0, 0.0)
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
	var types := {}
	var bons := 0
	var ecart := INF
	var signatures := {}
	var total := 0
	var compte := {"lunes": 0, "verrouillées": 0, "sans air": 0, "vivantes": 0, "marées": 0, "toupies": 0, "anneaux": 0}
	var phenomenes := {"mer qui gèle et dégèle": 0, "lave à croûte": 0}
	var n := 100
	for g in n:
		var s := Systeme.new(g * 7919 + 1)
		for i in s.mondes.size():
			var m := s.mondes[i]
			total += 1
			types[m.fiche("nom")] = types.get(m.fiche("nom"), 0) + 1
			compte["lunes"] += 1 if m.parent >= 0 else 0
			compte["verrouillées"] += 1 if m.verrou else 0
			compte["sans air"] += 1 if m.pression <= 0.0 else 0
			compte["vivantes"] += 1 if m.vie > 0.1 else 0
			compte["marées"] += 1 if m.marees > 0.0 else 0
			compte["toupies"] += 1 if m.legerete > 0.2 else 0
			compte["anneaux"] += 1 if m.anneau_bords != Vector2.ZERO else 0
			var teinte := Color(m.sol[1].x, m.sol[1].y, m.sol[1].z)
			var ciel: Vector3 = m.fiche("beta") * 270.0
			signatures[[m.type, m.forme, int(teinte.h * 8.0), int(teinte.v * 4.0), int(Color(ciel.x, ciel.y, ciel.z).h * 6.0), m.flore[2]]] = true
			if m.liquide in [Monde.EAU, Monde.LAVE]:
				var c := Climat.new(m)
				var vu := {}
				for k in 40:
					c.chaud = Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 40.0)
					vu[c.solide(Vector3(0.9, 0.44, 0.0).normalized()) > 0.5] = true
				if vu.size() == 2:
					phenomenes["mer qui gèle et dégèle" if m.liquide == Monde.EAU else "lave à croûte"] += 1
		# La planète de départ doit être vivable, là où l'on arrive.
		var d := s.mondes[s.depart]
		var c := Climat.new(d)
		s.situer_climat(s.depart, c, 0.0, true)
		var t := c.air(s.lieu_depart(), 5.0)
		if d.pression > 0.3 and d.liquide != Monde.LAVE and d.parent < 0 and t > -12.0 and t < 42.0:
			bons += 1
		for tps in range(0, 7200, 900):
			for i in s.mondes.size():
				for j in i:
					ecart = minf(ecart, s.position(i, tps).distance_to(s.position(j, tps)) - s.mondes[i].rayon - s.mondes[j].rayon)
	print("       types : ", types)
	print("       ", compte, " sur ", total, " ; ", phenomenes)
	ok(types.size() >= 10, "%d types différents" % types.size())
	ok(bons == n, "planète de départ vivable : %d sur %d" % [bons, n])
	ok(signatures.size() > total * 0.75, "%d planètes, %d apparences différentes" % [total, signatures.size()])
	ok(ecart > 2500.0, "astres jamais trop proches (%.0f m)" % ecart)
	ok(phenomenes["mer qui gèle et dégèle"] > 15 and phenomenes["lave à croûte"] > 8 and compte["marées"] > 15, "phénomènes présents")
	# Lois
	var gros := Monde.new({"eclairement": 1.0, "gaz": 1.0, "gravite": 14.0, "rayon": 1500.0}, 3)
	var petit := Monde.new({"eclairement": 1.0, "gaz": 1.0, "gravite": 4.5, "rayon": 450.0}, 3)
	ok(gros.pression > 0.3 and petit.pression == 0.0, "une petite lune perd son air, pas une grosse planète")
	var pres := Monde.new({"eclairement": 4.0, "gaz": 1.0, "gravite": 14.0, "rayon": 1700.0, "volcan": 0.0}, 3)
	var loin := Monde.new({"eclairement": 0.15, "gaz": 1.0, "gravite": 14.0, "rayon": 1700.0, "volcan": 0.0}, 3)
	ok(pres.t_moyenne > loin.t_moyenne + 80.0, "près %.0f degrés, loin %.0f" % [pres.t_moyenne, loin.t_moyenne])
	ok(petit.taille_arbre > gros.taille_arbre and petit.amplitude > gros.amplitude, "relief et formes plus hauts quand la pesanteur est faible")
	# Éclipses
	var eclipses := 0
	var froid := 0.0
	for g in 30:
		var s := Systeme.new(g * 7919 + 1)
		for i in s.mondes.size():
			var c := Climat.new(s.mondes[i])
			var vue := false
			for k in 160:
				s.situer_climat(i, c, k * 6.0, true)
				var e := c.eclipse(c.soleil * s.mondes[i].rayon)
				if e > 0.7:
					vue = true
					var o := c.occulteur
					var avec := c.air(c.soleil, 0.0)
					c.occulteur = Vector4.ZERO
					froid = maxf(froid, c.air(c.soleil, 0.0) - avec)
					c.occulteur = o
			eclipses += 1 if vue else 0
	ok(eclipses > 15 and froid > 15.0, "éclipses sur %d astres, jusqu'à %.0f degrés de moins" % [eclipses, froid])
	# Marée : le sol suit, et l'estran se découvre
	for g in 200:
		var s := Systeme.new(g)
		var i := s.mondes.map(func(m: Monde) -> bool: return m.marees > 4.0).find(true)
		if i < 0:
			continue
		var r := Relief.new(s.mondes[i])
		s.situer_climat(i, r.climat, 0.0, true)
		var decouvert := 0
		var juste := true
		for k in 6000:
			var d := Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9 + 1.0)).normalized()
			var f := r.profondeur(d)
			if f > 0.0:
				var b := r.climat.baisse(d)
				if f < b:
					decouvert += 1
				if f > b + 3.0 and absf(r.hauteur_sol(d) - (r.mer - b)) > 0.4:
					juste = false
		ok(juste and decouvert > 20, "marée de %.0f m sur %s : %d points découverts sur 6000" % [s.mondes[i].marees, s.mondes[i].nom, decouvert])
		break
	# Chaque forme de relief
	for f in Monde.FORMES.size():
		var pires := 100
		var hmax := 0.0
		for g in 4:
			var m := Monde.new({"lune": g == 3, "eclairement": [1.0, 3.0, 0.3, 0.8][g]}, 1000 + g * 77)
			m.forme = f
			var x := _mesure(Relief.new(m))
			pires = mini(pires, x[0])
			hmax = maxf(hmax, x[1])
			if x[2] > 3:
				ok(false, "%s : relief hors bornes" % Monde.FORMES[f])
		ok(pires >= 6, "forme %s : posable à %d %% au moins, jusqu'à %.0f m" % [Monde.FORMES[f], pires, hmax])
	# Éruption
	var e := Eruption.new(0.9, 5)
	var suite := []
	for k in 60 * 900:
		var avant := e.phase
		e.pas(1.0 / 60.0)
		if e.phase != avant:
			suite.append(e.phase)
	ok(suite.size() >= 3 and suite[0] == Eruption.ANNONCE and suite[1] == Eruption.ERUPTION, "éruptions d'une naine rouge en 15 min : %d" % (suite.count(Eruption.ERUPTION)))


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


## Étape 6 : fréquence, et chaque anomalie praticable à chaque force.
func _anomalies() -> void:
	var compte := {}
	var total := 0
	var sans := 0
	var depart := 0
	for g in 100:
		var s := Systeme.new(g * 7919 + 1)
		var n := 0
		for m in s.mondes:
			total += 1
			if m.anomalie != Monde.AUCUNE:
				n += 1
				compte[m.anomalie] = compte.get(m.anomalie, 0) + 1
		sans += int(n == 0)
		depart += int(s.mondes[s.depart].anomalie != Monde.AUCUNE)
	var somme: int = compte.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	print("       anomalies : ", compte, ", ", somme, " sur ", total)
	ok(sans == 0 and depart == 0 and compte.size() == 5, "au moins une planète étrange par système, jamais au départ")
	ok(somme > total * 0.18 and somme < total * 0.36, "planètes étranges : %d %%" % (somme * 100 / total))
	for a in range(1, 6):
		for f in 3:
			var pire := 100
			var hmax := 0.0
			var zone := 0.0
			var cree := 0.0
			var cout := 0.0
			var dehors := 0
			for g in 4:
				var m := Monde.new({"lune": g == 3, "eclairement": [1.0, 2.0, 0.4, 0.8][g], "anomalie": a, "force": f}, 500 + g * 31)
				var t := Time.get_ticks_usec()
				var r := Relief.new(m)
				cree = maxf(cree, (Time.get_ticks_usec() - t) / 1000.0)
				t = Time.get_ticks_usec()
				for i in 4:
					r.morceau(i, 4, 3 * i, 5)
				cout = maxf(cout, (Time.get_ticks_usec() - t) / 4000.0)
				var x := _mesure(r)
				pire = mini(pire, x[0])
				hmax = maxf(hmax, x[1])
				dehors += x[2]
				for k in 500:
					zone += r.etrangete(Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9 + 1.0)).normalized()) / 2000.0
				if g == 1 and f == 2:
					R = r.rayon
					_raccords(r)
			ok(pire >= 6 and dehors <= 3, "anomalie %d force %d : posable %d %%, étrange %.0f %%, haut %.0f m, création %.0f ms, morceau %.1f ms, hors bornes %d" % [a, f, pire, zone * 100.0, hmax, cree, cout, dehors])
	for a in range(1, 6):
		_marcheur(a)
	_perchoirs()


## À pied, posé n'importe où en zone étrange : jamais sous le sol, rarement prisonnier.
func _marcheur(a: int) -> void:
	var prison := 0
	var lieux := 0
	var sous := 0.0
	for g in 2:
		var r := Relief.new(Monde.new({"eclairement": 1.0, "anomalie": a, "force": 2 - g}, 540 + g * 31))
		var m := Marche.new(r, Vol.new(r, r.zone_plate(DEPART)))
		for k in 1500:
			var d := Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9 + 1.0)).normalized()
			if lieux >= 20 * (g + 1):
				break
			if r.etrangete(d) < 0.7 or r.profondeur(d) > 0.0:
				continue
			lieux += 1
			var libre := false
			for cap in 6:
				m.sortir()
				m.pos = d * (r.rayon + r.hauteur_sol(d) + 0.1)
				m.avant = Marche._plat(Vector3(sin(cap * 1.05 + k), cos(cap * 2.1), cos(cap * 1.05 + k)), d)
				var depart := m.pos
				for i in 60 * 14:
					m.manche = Vector2(0, 1)
					m.saut = i % 50 == 0
					m.pas(1.0 / 60.0, PackedVector4Array())
					sous = minf(sous, m.pos.length() - r.rayon - r.hauteur_sol(m.pos.normalized()))
				if m.pos.distance_to(depart) > 35.0:
					libre = true
					break
			prison += int(not libre)
	ok(sous > -0.6 and prison <= lieux / 10, "anomalie %d à pied : prisonnier %d fois sur %d, au plus %.2f m sous le sol" % [a, prison, lieux, -sous])


## Se poser, marcher et tomber sur ce qui dépasse du sol ; ne jamais traverser.
func _perchoirs() -> void:
	for a: int in [Monde.INVERSEE, Monde.MAGNETIQUE, Monde.CRISTALLINE]:
		var r := Relief.new(Monde.new({"eclairement": 1.0, "anomalie": a, "force": 2}, 540))
		var s := r.structures
		var o: Structures.Objet = null
		for x in s.objets:
			if x != null and (o == null or x.taille > o.taille) and r.hauteur(x.c) > r.mer + 1.0:
				o = x
		var b := s.bornes(o.c)
		var milieu := o.dir(Vector2(0.2, 0.3), r.rayon)
		ok(s.nombre > 5 and b.y > b.x, "structures de %d : %d, dessus %.0f m, dessous %.0f m, sol %.0f m" % [a, s.nombre, b.y, b.x, r.hauteur(o.c)])
		# Contact continu d'une maille à l'autre
		var saut := 0.0
		if a == Monde.MAGNETIQUE:
			milieu = o.dir(Vector2(0.3, 0.0), r.rayon)  # le long de l'arche
		if a == Monde.CRISTALLINE:
			# Partir du côté plein, pas de l'ouverture.
			milieu = o.dir(Vector2.from_angle((o.trou + o.n) * 0.5 * TAU / o.n) * 0.3, r.rayon)
		var avant := s.bornes(milieu).y
		for k in 400:
			var y := s.bornes((milieu + (Vector3.ZERO if k == 0 else (milieu - o.c).normalized() * k * o.taille * 0.6 / 400.0 / r.rayon)).normalized()).y
			saut = maxf(saut, absf(y - avant))
			avant = y
		ok(saut < 1.2, "dessus continu (saut %.2f m)" % saut)
		# Monter dessous : on est arrêté
		var v := Vol.new(r, r.zone_plate(o.c))
		v.pose = false
		v.train = true
		v.pos = o.c * (r.rayon + minf(b.x - 6.0, (b.x + maxf(r.hauteur(o.c), 0.0)) * 0.5 + 3.0))
		if b.x - r.hauteur(o.c) > 12.0:
			v.gaz = 0.8
			var passe := false
			for i in 400:
				v.pas(1.0 / 60.0)
				passe = passe or r.perche(v.pos)
			ok(not passe, "on ne traverse pas par-dessous")
		if a != Monde.INVERSEE:
			continue
		v = Vol.new(r, r.zone_plate(o.c))
		v.contact.connect(func(q: String, _n: float) -> void: dernier = q)
		dernier = ""
		v.pose = false
		v.train = true
		v.pos = o.c * (r.rayon + b.y + 30.0)
		v.gaz = 0.36
		for i in 60 * 40:
			v.pas(1.0 / 60.0)
			if v.pose:
				break
		ok(v.pose and r.perche(v.pos), "posé sur une île (%s)" % dernier)
		var m := Marche.new(r, v)
		m.sortir()
		ok(r.perche(m.pos), "on sort sur l'île")
		m.avant = Marche._plat(m.pos - v.pos, m.pos.normalized())
		var chutes := [0.0]
		m.chute.connect(func(x: float) -> void: chutes[0] = x)
		var tombe := false
		for i in 60 * 60:
			m.manche = Vector2(0, 1)
			m.pas(1.0 / 60.0, PackedVector4Array())
			if not r.perche(m.pos) and m.au_sol:
				tombe = true
				break
		ok(tombe and chutes[0] > 5.0, "au bord de l'île, on tombe (%.0f m/s)" % chutes[0])


## Étape 7 : chaque matière existe quelque part, tient à la physique et se marche.
func _matieres() -> void:
	ok(Matiere.T.size() == 30 and Matiere.T.all(func(l: Array) -> bool: return l.size() == Matiere.COL.size()), "30 matières complètes")
	var vues := {}
	var chimies := {}
	var sures := true
	var somme := 0
	var astres := 0
	for g in 150:
		var s := Systeme.new(g * 7919 + 1)
		chimies[Matiere.CHIMIES[s.chimie]] = chimies.get(Matiere.CHIMIES[s.chimie], 0) + 1
		for m in s.mondes:
			var ici := {}
			for x in m.matieres:
				vues[Matiere.nom(x)] = vues.get(Matiere.nom(x), 0) + 1
				ici[x] = true
			somme += ici.size()
			astres += 1
			if m.anomalie in Monde.PIERRES:
				var y := Matiere.nom(Monde.PIERRES[m.anomalie])
				vues[y] = vues.get(y, 0) + 1
		for x in s.mondes[s.depart].matieres:
			sures = sures and x in Matiere.SURES
	print("       matières : ", vues)
	print("       chimies : ", chimies)
	var absentes := []
	for x in 30:
		if not vues.has(Matiere.nom(x)):
			absentes.append(Matiere.nom(x))
	ok(absentes.is_empty(), "toutes les matières se rencontrent %s" % [absentes])
	ok(sures, "départ sans sol piégé")
	var moy := float(somme) / astres
	ok(moy > 3.0 and moy < 5.7, "%.1f matières par planète" % moy)
	# Le sol suit le soleil à sa façon
	var c := Climat.new(Monde.new({"lune": true, "eclairement": 1.0}, 77))
	c.soleil = Vector3.RIGHT
	c.chaud = c.soleil.rotated(Vector3.UP, 0.35)
	var t := []
	for x: int in [Matiere.POUSSIERE, Matiere.BASALTE]:
		t.append_array([c.surface(Vector3.RIGHT, 0.0, x), c.surface(Vector3.LEFT, 0.0, x)])
	ok(t[0] - t[1] > 2.0 * (t[2] - t[3]), "poussière %.0f / %.0f degrés, basalte %.0f / %.0f" % t)
	# Marche : arrêt et vitesse
	var plat := Monde.new({"vivable": true, "rayon": 1500.0, "gravite": 14.0, "eau": 0.6, "volcan": 0.1, "jour": 600.0}, 4)
	plat.liquide = Monde.SEC
	plat.givre = false
	var r := Relief.new(plat)
	R = r.rayon
	var arrets := {}
	var vitesses := {}
	for x: int in [Matiere.GRANITE, Matiere.GLACE, Matiere.SABLE, Matiere.GRAPHITE]:
		for i in 6:
			plat.matieres[i] = x
		var v := Vol.new(r, r.zone_plate(DEPART))
		var m := Marche.new(r, v)
		m.sortir()
		m.avant = -v.base.x
		for i in 240:
			m.manche = Vector2(0, 1)
			m.pas(1.0 / 60.0, PackedVector4Array())
		vitesses[x] = m.vit.length()
		var p := m.pos
		m.manche = Vector2.ZERO
		for i in 240:
			m.pas(1.0 / 60.0, PackedVector4Array())
		arrets[x] = m.pos.distance_to(p)
	ok(arrets[Matiere.GLACE] > 6.0 * arrets[Matiere.GRANITE] and arrets[Matiere.GLACE] > 5.0, "arrêt : granite %.1f m, graphite %.1f m, glace %.1f m" % [arrets[Matiere.GRANITE], arrets[Matiere.GRAPHITE], arrets[Matiere.GLACE]])
	ok(vitesses[Matiere.SABLE] < vitesses[Matiere.GRANITE] * 0.85, "course : granite %.1f m/s, sable %.1f" % [vitesses[Matiere.GRANITE], vitesses[Matiere.SABLE]])
	# Contact : même température, métal contre ponce
	var pose := Vol.new(r, r.zone_plate(DEPART))
	var pertes := []
	for x: int in [Matiere.FER, Matiere.PONCE]:
		var s := Survie.new()
		s.temperature = 2.0
		s.sol_t = -80.0
		s.matiere = x
		for i in 60:
			s.pas(0.5, true, 0.3, pose, 1.0, 0.0)
		pertes.append(100.0 - s.chaleur * 100.0)
	ok(pertes[0] > 5.0 * pertes[1] and pertes[0] > 15.0, "sol à -80 : en 30 s, le fer prend %.0f %% de chaleur, la ponce %.0f %%" % pertes)
