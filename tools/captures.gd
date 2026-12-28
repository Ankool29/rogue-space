extends Node
## Captures : xvfb-run godot --path . res://tools/captures.tscn
var jeu: Node


func _ready() -> void:
	jeu = load("res://main.tscn").instantiate()
	add_child(jeu)
	jeu.set_process(false)
	DirAccess.make_dir_absolute("res://captures")
	await vue("1_sol", func(v: Vol) -> void: pass)
	await vue("2_bas", func(v: Vol) -> void: placer(v, v.relief.zone_plate(Reglages.DEPART), 45.0, false, 0.02))
	await vue("3_haut", func(v: Vol) -> void: placer(v, Reglages.DEPART + Vector3(0.5, 0.1, 0), 420.0, false, -0.25))
	await vue("4_espace", func(v: Vol) -> void: placer(v, Reglages.DEPART + Vector3(0.4, 0.5, 0), 2600.0, false, -0.85))
	await vue("5_couchant", func(v: Vol) -> void: placer(v, Vector3(-0.8, 0.45, 0.45), 90.0, false, 0.05))
	await vue("6_nuit", func(v: Vol) -> void: placer(v, -Reglages.SOLEIL, 18.0, true, 0.0))
	await vol_continu()
	get_tree().quit()


func placer(v: Vol, d: Vector3, h: float, train: bool, pente: float) -> void:
	d = d.normalized()
	v.pose = false
	v.train = train
	v.gaz = 0.5 if train else 0.8
	v.pos = d * (Reglages.RAYON + maxf(h, h + v.relief.hauteur_sol(d)))
	v.base = Vol._horizontale(d, Reglages.SOLEIL - d * 0.3)
	v.base = v.base.rotated(v.base.x, asin(pente))
	v.vit = Vector3.ZERO if train else -v.base.z * 90.0
	v._mesurer()


func vue(nom: String, f: Callable) -> void:
	f.call(jeu.vol)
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
		pire = maxf(pire, (Time.get_ticks_usec() - t) / 1000.0)
		if jeu.origine != avant:
			avant = jeu.origine
			origines += 1
		OS.delay_msec(4)
		await get_tree().process_frame
	print("vol continu : %d recentrages, image la plus lente %.1f ms (processeur), morceaux=%d, enfants=%d" % [origines, pire, jeu.planete.nb_affiches, jeu.planete.get_child_count()])
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://captures/7_apres_vol.png")
