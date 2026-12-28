extends SceneTree
## Vérification sans écran : scripts, forme de la planète, robot pilote.
## godot --headless --path . -s res://tools/verif.gd

const R := Reglages.RAYON
var echecs := 0
var dernier := ""


func ok(cond: bool, nom: String) -> void:
	print(("ok     " if cond else "ÉCHEC  ") + nom)
	if not cond:
		echecs += 1


func _initialize() -> void:
	for f in ["main", "reglages", "sim/relief", "sim/vol", "rendu/planete", "rendu/vaisseau", "interface/tableau"]:
		var s: GDScript = load("res://scripts/%s.gd" % f)
		ok(s != null and s.can_instantiate(), "script " + f)
	var relief := Relief.new(Reglages.GRAINE)
	_planete(relief)
	_raccords(relief)
	_robot(relief)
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
	ok(bas > Reglages.RELIEF_MIN and sommet < Reglages.RELIEF_MAX, "relief dans les bornes")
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
	var v := Vol.new(r, r.zone_plate(Reglages.DEPART))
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
	var w := Vol.new(r, r.zone_plate(Reglages.DEPART))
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
	w = Vol.new(r, r.zone_plate(Reglages.DEPART))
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
	# Limite de zone
	w.train = false
	w.pose = false
	w.gaz = 1.0
	w.manche = Vector2.ZERO
	for i in 6000:
		w.manche.y = clampf((0.98 + w.base.z.dot(w.pos.normalized())) * 3.0, -1, 1)
		w.pas(dt)
	ok(w.alt < Reglages.LIMITE_ALT + 500.0, "limite de zone (%.0f m)" % w.alt)
