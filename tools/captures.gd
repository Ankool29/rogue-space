extends Node
## Captures : xvfb-run godot --path . res://tools/captures.tscn
var jeu: Node
var lieu := Vector3.ONE
var soleil := Vector3.ONE


func _ready() -> void:
	load("res://scripts/main.gd").graine_voulue = Reglages.GRAINE
	jeu = load("res://main.tscn").instantiate()
	add_child(jeu)
	jeu.set_process(false)
	lieu = jeu.systeme.lieu_depart()
	soleil = jeu.soleil
	if OS.get_cmdline_user_args().has("univers"):
		await univers()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("galerie"):
		await galerie()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("genese"):
		await genese()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("anomalies"):
		await anomalies()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("sonde"):
		# Univers donnés ensuite, sinon au hasard ; photos dans user://sonde
		var gr := []
		var seule := -1
		for x: String in OS.get_cmdline_user_args():
			if x.is_valid_int():
				gr.append(int(x))
			elif x[0] == "j":
				seule = int(x.substr(1))
		var hote := get_parent()
		jeu.set_process(true)
		jeu.tableau.sonde.emit()
		await get_tree().create_timer(0.5).timeout
		var so: Sonde = get_children().filter(func(n: Node) -> bool: return n is Sonde)[0]
		await so.explorer(gr, seule)
		await photo("s_album")
		RenderingServer.render_loop_enabled = true
		so._montrer(0)
		await photo("s_grand")
		RenderingServer.render_loop_enabled = true
		so._fermer()
		await get_tree().create_timer(1.0).timeout
		print("retour au jeu : ", "ok" if jeu.is_inside_tree() and jeu.vol.pose else "ÉCHEC", " ", hote != null)
		await photo("s_retour")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("doigts"):
		await doigts()
		await tempete()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("voyage"):
		await voyage()
		get_tree().quit()
		return
	jeu.meteo.reste = 1.0e9  # temps calme, sauf quand on demande une tempête
	DirAccess.make_dir_absolute("res://captures")
	await vue("1_sol", func(v: Vol) -> void: pass)
	await vue("2_bas", func(v: Vol) -> void: placer(v, v.relief.zone_plate(lieu), 45.0, false, 0.02))
	await vue("3_haut", func(v: Vol) -> void: placer(v, lieu + Vector3(0.5, 0.1, 0), 420.0, false, -0.25))
	await vue("4_espace", func(v: Vol) -> void: placer(v, lieu + Vector3(0.4, 0.5, 0), 2600.0, false, -0.85))
	await vue("5_couchant", func(v: Vol) -> void: placer(v, Vector3(-0.8, 0.45, 0.45), 90.0, false, 0.05))
	await vue("6_nuit", func(v: Vol) -> void: placer(v, -soleil, 18.0, true, 0.0))
	await vol_continu()
	await a_pied()
	await doigts()
	await tempete()
	get_tree().quit()


func placer(v: Vol, d: Vector3, h: float, train: bool, pente: float) -> void:
	d = d.normalized()
	v.pose = false
	v.train = train
	v.gaz = 0.5 if train else 0.8
	v.pos = d * (v.relief.rayon + maxf(h, h + v.relief.hauteur_sol(d)))
	v.base = Vol._horizontale(d, soleil - d * 0.3)
	v.base = v.base.rotated(v.base.x, asin(pente))
	v.vit = Vector3.ZERO if train else -v.base.z * 90.0
	v._mesurer()


func vue(nom: String, f: Callable) -> void:
	f.call(jeu.vol)
	jeu.systeme.situer_climat(jeu.ici, jeu.relief.climat, jeu.temps, true)
	jeu._climat(0.0)
	jeu._vue = jeu.vol.base.get_rotation_quaternion()
	jeu._recul = Vector3(0, 9, 20) if jeu.vol.train else Vector3(0, 5.5, 21)
	jeu._recentrer(true)
	for i in 400:
		jeu._afficher(0.016)
		if i > 8 and not jeu.planete.occupee():
			break
		await get_tree().process_frame if i % 20 == 0 else get_tree().create_timer(0.02).timeout
	for i in 4:
		jeu._afficher(0.016)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://captures/%s.png" % nom)
	print(nom, " morceaux=", jeu.planete.nb_affiches)


## Vrai vol, image par image : décollage, montée, demi-tour de planète.
## Contrôle le recentrage du monde et l'arrivée des morceaux.
func vol_continu() -> void:
	RenderingServer.render_loop_enabled = false
	jeu.vol = Vol.new(jeu.relief, jeu._depart)
	jeu.tableau.vol = jeu.vol
	var v: Vol = jeu.vol
	v.gaz = 1.0
	var pire := 0.0
	var couts: Array[float] = []
	var origines := 0
	var avant: Vector3 = jeu.origine
	for i in 3000:
		if i == 240:
			v.basculer_train()
			v.gaz = 0.9
		if i > 240:
			var veut := clampf((260.0 - v.alt) / 400.0, -0.4, 0.6)
			v.manche.y = clampf((veut + v.base.z.dot(v.pos.normalized())) * 3.0, -1, 1)
		var t := Time.get_ticks_usec()
		jeu._process(1.0 / 60.0)
		var cout := (Time.get_ticks_usec() - t) / 1000.0
		if i > 5:
			couts.append(cout)
		pire = maxf(pire, cout)
		if jeu.origine != avant:
			avant = jeu.origine
			origines += 1
		OS.delay_msec(4)
		await get_tree().process_frame
	couts.sort()
	print("image : médiane %.1f ms, 99 %% sous %.1f ms, pire %.1f ms" % [couts[couts.size() / 2], couts[int(couts.size() * 0.99)], couts[-1]])
	print("vol continu : %d recentrages, image la plus lente %.1f ms (processeur), morceaux=%d, enfants=%d" % [origines, pire, jeu.planete.nb_affiches, jeu.planete.get_child_count()])
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://captures/7_apres_vol.png")


func a_pied() -> void:
	for cas: Array in [["8_sortie", lieu, 0.0, 0], ["9_course", lieu, 2.2, 420], ["a_nuit", -soleil + Vector3(0.2, 0.3, 0), 1.0, 120]]:
		jeu.vol = Vol.new(jeu.relief, jeu.relief.zone_plate(cas[1]))
		jeu.marche.vol = jeu.vol
		jeu.tableau.vol = jeu.vol
		jeu.a_pied = false
		jeu._recentrer(true)
		jeu._changer(true)
		jeu.marche.regarder(Vector2(cas[2], 0))
		jeu.decor._dernier = Vector3.ZERO
		for i in 120 + int(cas[3]):
			jeu.marche.manche = Vector2(0, 1) if i > 120 else Vector2.ZERO
			jeu._process(1.0 / 60.0)
			if i % 6 == 0:
				await get_tree().create_timer(0.02).timeout
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://captures/%s.png" % cas[0])
		print(cas[0], " morceaux=", jeu.planete.nb_affiches, " décor=", jeu.decor.nombre())


func toucher(doigt: int, p: Vector2, appui: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = doigt
	e.position = p
	e.pressed = appui
	Input.parse_input_event(e)
	await avancer(2)


func glisser(doigt: int, p: Vector2, d: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = doigt
	e.position = p + d
	e.relative = d
	Input.parse_input_event(e)
	await avancer(2)


func avancer(n: int) -> void:
	for i in n:
		jeu._process(1.0 / 60.0)
		await get_tree().process_frame


## Parcours complet avec les boutons : sortir, courir en regardant, sauter, remonter, décoller.
func doigts() -> void:
	RenderingServer.render_loop_enabled = false
	jeu.vol = Vol.new(jeu.relief, jeu._depart)
	jeu.marche.vol = jeu.vol
	jeu.tableau.vol = jeu.vol
	jeu.a_pied = false
	jeu.tableau.a_pied = false
	jeu._recentrer(true)
	var t: Tableau = jeu.tableau
	var r := []
	await toucher(0, t._bouton_train(), true)
	await toucher(0, t._bouton_train(), false)
	r.append(["sortir", jeu.a_pied])
	var p := Vector2(120, 1000)
	var debut: Vector3 = jeu.marche.pos
	await toucher(0, p, true)
	await glisser(0, p, Vector2(0, -80))
	var cap: Vector3 = jeu.marche.avant
	await toucher(1, Vector2(420, 500), true)
	await glisser(1, Vector2(420, 500), Vector2(60, 0))
	r.append(["regarder en courant", jeu.marche.avant.angle_to(cap) > 0.3])
	await avancer(60)
	r.append(["courir", jeu.marche.pos.distance_to(debut) > 4.0])
	await toucher(2, t._bouton_saut(), true)
	r.append(["sauter", not jeu.marche.au_sol])
	for i in 3:
		await toucher(i, p, false)
	r.append(["s'arrêter", jeu.marche.manche == Vector2.ZERO])
	jeu.marche.sortir()
	await avancer(2)
	await toucher(0, t._bouton_train(), true)
	await toucher(0, t._bouton_train(), false)
	r.append(["monter", not jeu.a_pied and not jeu.astronaute.visible])
	var z := t._zone_gaz()
	await toucher(0, Vector2(z.get_center().x, z.end.y), true)
	await glisser(0, Vector2(z.get_center().x, z.end.y), Vector2(0, -z.size.y))
	await avancer(120)
	r.append(["redécoller", not jeu.vol.pose and jeu.vol.alt_sol > 5.0])
	for x: Array in r:
		print("doigts : ", "ok     " if x[1] else "ÉCHEC  ", x[0])


func tempete() -> void:
	RenderingServer.render_loop_enabled = true
	for cas: Array in [["b_annonce", Meteo.ANNONCE, 12.0, 0, lieu, true], ["c_legere", Meteo.TEMPETE, 60.0, 0, lieu, true],
			["c_moyenne", Meteo.TEMPETE, 60.0, 1, lieu, true], ["c_violente", Meteo.TEMPETE, 60.0, 2, lieu, true],
			["d_nuit", Meteo.TEMPETE, 60.0, 1, -soleil + Vector3(0.2, 0.3, 0), true], ["e_vol_legere", Meteo.TEMPETE, 60.0, 0, lieu, false],
			["e_vol_moyenne", Meteo.TEMPETE, 60.0, 1, lieu, false], ["e_vol_violente", Meteo.TEMPETE, 60.0, 2, lieu, false], ["f_reveil", Meteo.CALME, 1.0e9, 0, lieu, true]]:
		jeu.vol = Vol.new(jeu.relief, jeu.relief.zone_plate(cas[4]))
		jeu.marche.vol = jeu.vol
		jeu.tableau.vol = jeu.vol
		jeu.a_pied = false
		jeu.tableau.a_pied = false
		jeu.survie.oxygene = 0.62
		jeu.survie.chaleur = 0.2 if cas[0] == "c_violente" else 0.7
		jeu.survie.sante = 0.55 if cas[0] == "c_violente" else 1.0
		jeu.survie.carburant = 0.4
		jeu.meteo.phase = cas[1]
		jeu.meteo.reste = cas[2]
		jeu.meteo.sorte = cas[3]
		jeu.meteo.force = 0.0 if cas[1] == Meteo.CALME else jeu.meteo.intensite() * (0.11 if cas[1] == Meteo.ANNONCE else 1.0)
		jeu._recentrer(true)
		if cas[5]:
			jeu._changer(true)
		else:
			placer(jeu.vol, jeu.relief.zone_plate(cas[4]), 40.0, false, 0.02)
			jeu._vue = jeu.vol.base.get_rotation_quaternion()
		jeu.decor._dernier = Vector3.ZERO
		var pire := 0.0
		for i in 70:
			if i == 60 and cas[0] == "f_reveil":
				jeu.survie.blesser(2.0, "Plus d'oxygène")
			var t := Time.get_ticks_usec()
			jeu._process(1.0 / 60.0)
			pire = maxf(pire, (Time.get_ticks_usec() - t) / 1000.0)
			if i % 5 == 0:
				await get_tree().create_timer(0.02).timeout
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://captures/%s.png" % cas[0])
		print("image ", cas[0], " pire %.1f ms" % pire, " à pied=", jeu.a_pied, " santé=%.2f" % jeu.survie.sante)


## Chaque planète vue du sol et de l'espace, le ciel de nuit, l'approche.
func univers() -> void:
	jeu.meteo.reste = 1.0e9
	DirAccess.make_dir_absolute("res://captures")
	for m: Monde in jeu.systeme.mondes:
		print(m.nom, " ", m.fiche("nom"), " rayon ", m.rayon, " orbite ", roundi(m.orbite))
	await vue("u0_loin", func(v: Vol) -> void:
		var but: Vector3 = jeu.systeme.vue(jeu.ici, (jeu.ici + 1) % jeu.planetes.size(), 0.0).origin
		placer(v, but.normalized() + Vector3(0.1, 0.3, 0), 2500.0, false, 0.0)
		v.base = Basis.looking_at(but - v.pos, v.pos.normalized()))
	for j in jeu.planetes.size():
		if j != jeu.ici:
			jeu._passer(j)
		jeu.meteo.reste = 1.0e9
		soleil = jeu.systeme.soleil(j, 0.0)
		lieu = soleil.rotated(Vector3.UP, -0.9)
		await vue("u%d_a" % (j + 1), func(v: Vol) -> void: placer(v, lieu, 2300.0, false, -0.8))
		await vue("u%d_b" % (j + 1), func(v: Vol) -> void: placer(v, v.relief.zone_plate(lieu + Vector3(0.1, 0.25, 0)), 30.0, false, 0.03))
		await vue("u%d_c" % (j + 1), func(v: Vol) -> void: placer(v, soleil.rotated(Vector3.UP, 1.62), 60.0, false, 0.08))


## Voyage avec l'icône, image par image, jusqu'à l'atterrissage.
func voyage() -> void:
	RenderingServer.render_loop_enabled = false
	if jeu.ici != jeu.systeme.depart:
		jeu._passer(jeu.systeme.depart)
	var v: Vol = jeu.vol
	var t: Tableau = jeu.tableau
	jeu.meteo.reste = 1.0e9
	jeu.survie.carburant = 1.0
	var vers: int = (jeu.ici + 2) % jeu.planetes.size()
	var but: Vector3 = jeu.systeme.vue(jeu.ici, vers, jeu.temps).origin
	placer(v, but + Vector3(1500, 3000, 0), 1500.0, false, 0.0)
	v.base = Basis.looking_at(but - v.pos, v.pos.normalized())
	jeu._vue = v.base.get_rotation_quaternion()
	jeu._recentrer(true)
	await avancer(30)
	await photo("v1_vise")
	await toucher(0, t._bouton_propulsion(), true)
	await toucher(0, t._bouton_propulsion(), false)
	print("propulsion : ", "ok" if v.propulsion else "ÉCHEC", " vers ", jeu.systeme.mondes[vers].nom)
	var couts: Array[float] = []
	var n := 0
	while v.propulsion and n < 6000:
		var u := Time.get_ticks_usec()
		var j: int = jeu.ici
		jeu._process(1.0 / 60.0)
		var c := (Time.get_ticks_usec() - u) / 1000.0
		couts.append(c)
		if j != jeu.ici:
			print("changement de planète : image de %.1f ms" % c)
		OS.delay_msec(3)
		await get_tree().process_frame
		n += 1
		if n == 900:
			await photo("v2_trajet")
	print("arrivée en %.0f s sur %s, altitude %.0f m" % [n / 60.0, jeu.relief.monde.nom, v.alt])
	await photo("v3_arrivee")
	# Descente puis atterrissage
	n = 0
	while not v.pose and n < 6000:
		var veut := clampf((60.0 - v.alt_sol) / 300.0, -0.6, 0.3)
		if not v.train:
			v.gaz = 0.6
			v.manche.y = clampf((veut + v.base.z.dot(v.pos.normalized())) * 3.0, -1, 1)
			if v.alt_sol < 110.0:
				v.basculer_train()
				v.manche = Vector2.ZERO
		else:
			v.gaz = 0.1 if v.alt_sol > 60.0 else (0.25 if v.alt_sol > 12.0 else 0.36)
			# Avance tant que le sol dessous est trop en pente.
			var pente := Vol._normale(v._sous_les_pieds()).angle_to(v.pos.normalized())
			v.manche.y = 1.0 if pente > 0.18 and v.alt_sol > 4.0 else 0.0
			if pente > 0.18 and v.alt_sol < 25.0:
				v.gaz = 0.6
		var u := Time.get_ticks_usec()
		jeu._process(1.0 / 60.0)
		couts.append((Time.get_ticks_usec() - u) / 1000.0)
		if n % 600 == 0:
			print("  descente ", n / 60, " s, sol à %.0f m, train %s" % [v.alt_sol, v.train])
		if n % 2 == 0:
			await get_tree().process_frame
		n += 1
	couts.sort()
	print("posé : ", v.pose, " en %.0f s ; image médiane %.1f ms, 99 %% sous %.1f, pire %.1f" % [n / 60.0, couts[couts.size() / 2], couts[int(couts.size() * 0.99)], couts[-1]])
	await avancer(60)
	await photo("v4_pose")
	await toucher(0, t._bouton_univers(), true)
	await toucher(0, t._bouton_univers(), false)
	print("nouvel univers, confirmation demandée : ", "ok" if t._confirme > 0.0 else "ÉCHEC")


func photo(nom: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://captures/%s.png" % nom)
	RenderingServer.render_loop_enabled = false


## Beaucoup de planètes de plusieurs univers, de l'espace et du sol, pour juger la variété.
func galerie() -> void:
	remove_child(jeu)
	jeu.queue_free()
	var n := 0
	for g: int in [2812, 101, 202, 303, 404]:
		load("res://scripts/main.gd").graine_voulue = g
		jeu = load("res://main.tscn").instantiate()
		var debut := Time.get_ticks_msec()
		add_child(jeu)
		print("univers ", g, " prêt en ", Time.get_ticks_msec() - debut, " ms, ", jeu.systeme.mondes.size(), " astres")
		jeu.set_process(false)
		jeu.tableau.visible = false
		for j in jeu.planetes.size():
			if j != jeu.ici:
				jeu._passer(j)
			jeu.meteo.reste = 1.0e9
			var m: Monde = jeu.relief.monde
			soleil = jeu.systeme.soleil(j, 0.0)
			lieu = soleil.rotated(Vector3.UP, -0.8)
			print("%02d %s %s %s, mer %d %%, %s" % [n, m.nom, m.fiche("nom"), Monde.FORMES[m.forme], m.part_mer * 100, "anneaux" if m.anneau_bords.x > 0 else ("lune" if m.parent >= 0 else "")])
			await vue("g%02d_a" % n, func(v: Vol) -> void:
				placer(v, lieu, m.rayon * 1.7, false, -0.62))
			await vue("g%02d_b" % n, func(v: Vol) -> void:
				placer(v, v.relief.zone_plate(lieu), 9.0, true, 0.02)
				v.base = Vol._horizontale(v.pos.normalized(), soleil.cross(v.pos.normalized()) + soleil * 0.4))
			n += 1
		remove_child(jeu)
		jeu.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Charge un univers et se place dans le repère de la planète i.
func charger(g: int, i: int) -> void:
	if jeu:
		remove_child(jeu)
		jeu.queue_free()
		await get_tree().process_frame
	load("res://scripts/main.gd").graine_voulue = g
	jeu = load("res://main.tscn").instantiate()
	add_child(jeu)
	jeu.set_process(false)
	jeu.meteo.reste = 1.0e9
	jeu.eruption.reste = 1.0e9
	if i != jeu.ici:
		jeu._passer(i)
		jeu.meteo.reste = 1.0e9
	jeu._a_presenter = false


## Premier astre qui remplit une condition : [graine, rang].
func chercher(f: Callable) -> Array:
	for g in range(1, 400):
		var s := Systeme.new(g)
		for i in s.mondes.size():
			if f.call(s.mondes[i]):
				return [g, i]
	return [1, 0]


## Phénomènes de l'étape 5 : planète œil, gel nocturne, croûte de lave, éclipse, marée, aurore.
func genese() -> void:
	RenderingServer.render_loop_enabled = true
	var a := chercher(func(m: Monde) -> bool: return m.type == Monde.OEIL and m.part_mer > 0.4)
	await charger(a[0], a[1])
	print("œil ", a, " ", jeu.relief.monde.t_moyenne, " verrou ", jeu.relief.monde.t_verrou)
	jeu.tableau.presenter(jeu.relief.monde)
	await vue("p1_oeil", func(v: Vol) -> void:
		placer(v, Vector3(-0.15, 0.45, 1.0), v.relief.rayon * 2.2, false, -0.85))
	# Mer gelée la nuit
	a = chercher(func(m: Monde) -> bool: return m.liquide == Monde.EAU and not m.verrou and m.vie > 0.4 and m.t_moyenne - 0.32 * m.t_jour < m.gel - 4.0 and m.t_moyenne > 4.0 and m.part_mer > 0.3)
	await charger(a[0], a[1])
	var m: Monde = jeu.relief.monde
	print("gel ", a, " ", m.t_moyenne, " jour ", m.t_jour, " gel ", m.gel)
	for cas: Array in [["p2_mer_jour", -0.6], ["p3_mer_nuit", 1.45]]:
		var cible_mer := Vector3.ZERO
		var s0: Vector3 = jeu.relief.climat.soleil.rotated(Vector3.UP, cas[1])
		for k in 4000:
			var d := (s0 + Vector3(sin(k * 1.3), sin(k * 0.7), cos(k * 1.9)) * 0.0004 * k).normalized()
			if jeu.relief.profondeur(d) > 5.0 and (jeu.relief.climat.solide(d) > 0.95) == (cas[0] == "p3_mer_nuit"):
				cible_mer = d
				break
		await vue(cas[0], func(v: Vol) -> void:
			placer(v, cible_mer, 22.0, true, 0.0))
		print(cas[0], " solide=", jeu.relief.climat.solide(cible_mer), " air=", jeu.survie.temperature)
	# Lave et croûte
	a = chercher(func(x: Monde) -> bool: return x.liquide == Monde.LAVE and x.t_jour > 60.0 and x.part_mer > 0.2)
	await charger(a[0], a[1])
	for cas: Array in [["p4_lave_jour", -0.3], ["p5_lave_nuit", 2.9]]:
		await vue(cas[0], func(v: Vol) -> void:
			placer(v, jeu.relief.climat.soleil.rotated(Vector3.UP, cas[1]), v.relief.rayon * 0.35, false, -0.6))
	# Éclipse : on avance le temps jusqu'à ce que le soleil soit caché
	for g in range(1, 60):
		await charger(g, Systeme.new(g).depart)
		var c: Climat = jeu.relief.climat
		var trouve := false
		for k in 400:
			jeu.temps = k * 4.0
			jeu.systeme.situer_climat(jeu.ici, c, jeu.temps, true)
			if c.occulteur.w > 0.0:
				for q in 60:
					var d := (c.soleil + Vector3(sin(q * 1.1), cos(q * 1.7), sin(q * 2.3)) * 0.5).normalized()
					if c.eclipse(d * jeu.relief.rayon) > 0.95 and not jeu.relief.monde.verrou:
						lieu = d
						trouve = true
						break
			if trouve:
				break
		if trouve:
			print("éclipse univers ", g, " t=", jeu.temps)
			await vue("p6_eclipse_sol", func(v: Vol) -> void:
				placer(v, lieu, 30.0, false, 0.35))
			var garde: Vector3 = lieu
			await vue("p7_eclipse_haut", func(v: Vol) -> void:
				placer(v, garde + Vector3(0.2, 0.5, 0.1), 2600.0, false, -0.8))
			break
	# Aurore
	a = chercher(func(x: Monde) -> bool: return x.vie > 0.4 and x.pression > 0.8 and x.chaleur_etoile < 4000.0 and not x.verrou)
	await charger(a[0], a[1])
	jeu.eruption.aurore = 1.0
	RenderingServer.global_shader_parameter_set("aurore", 1.0)
	await vue("p8_aurore", func(v: Vol) -> void:
		placer(v, v.relief.zone_plate(-jeu.relief.climat.soleil), 25.0, false, 0.12))


## Étape 6 : chaque anomalie, de l'espace, en vol et du sol. Option « a3 » : une seule ; « r5 » : sauter 5 planètes.
func anomalies() -> void:
	DirAccess.make_dir_absolute("res://captures")
	var veut := 0
	var saute := 0
	for x: String in OS.get_cmdline_user_args():
		if x.length() == 2 and x[0] == "a":
			veut = int(x[1])
		if x.length() == 2 and x[0] == "r":
			saute = int(x[1])
	for a in range(1, 6):
		if veut and a != veut:
			continue
		var reste := [saute]
		var c := chercher(func(m: Monde) -> bool:
			if m.anomalie != a or m.force == 0 or m.parent >= 0 or m.pression < 0.3:
				return false
			reste[0] -= 1
			return reste[0] < 0)
		await charger(c[0], c[1])
		jeu.tableau.visible = false
		var r: Relief = jeu.relief
		var m := r.monde
		print("anomalie ", a, " force ", m.force, " univers ", c, " ", m.nom, " ", m.fiche("nom"), " vie %.2f" % m.vie, " g %.1f" % m.gravite)
		soleil = jeu.systeme.soleil(jeu.ici, 0.0)
		# Lieu étrange, éclairé, au-dessus de l'eau.
		var d0 := soleil
		var mieux := -1.0
		for k in 3000:
			var y := 1.0 - 2.0 * (k + 0.5) / 3000.0
			var d := Vector3(cos(k * 2.399963) * sqrt(1.0 - y * y), y, sin(k * 2.399963) * sqrt(1.0 - y * y))
			var n := 0.0
			if d.dot(soleil) > 0.45 and d.dot(soleil) < 0.85 and r.brut(d) > r.mer + 3.0:
				for q in 8:
					n += r.etrangete((d + Vector3(sin(q * 2.0), cos(q * 3.0), sin(q * 5.0)) * 0.06).normalized())
				n += sin(k * 7.0) * 0.5
				if n > mieux:
					mieux = n
					d0 = d
		await vue("n%d_a" % a, func(v: Vol) -> void: placer(v, d0, m.rayon * 1.5, false, -0.75))
		await vue("n%d_b" % a, func(v: Vol) -> void: placer(v, d0, 190.0, false, -0.30))
		await vue("n%d_c" % a, func(v: Vol) -> void:
			var p := d0
			for k in 60:
				p = v.relief.zone_plate((d0 + Vector3(sin(k * 2.0), cos(k * 3.0), sin(k * 5.0)) * 0.004 * k).normalized())
				if r.etrangete(p) > 0.5 and r.climat.eclipse(p * r.rayon) < 0.5:
					break
			placer(v, p, 9.0, true, 0.02)
			v.base = Vol._horizontale(v.pos.normalized(), soleil.cross(v.pos.normalized()) + soleil * 0.4))
