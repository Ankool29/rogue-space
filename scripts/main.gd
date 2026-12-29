extends Node3D
## Assemble la planète, le vaisseau, la caméra et les commandes.
## La simulation (Vol) travaille en coordonnées de planète ; l'affichage est
## recentré sur le vaisseau (origine) pour rester précis loin du centre.

static var graine_voulue := -1  # univers à créer au prochain chargement ; -1 : au hasard

var systeme: Systeme
var reliefs: Array[Relief] = []
var planetes: Array[Planete] = []
var ici := 0  # planète dont on suit le repère
var cible := -1  # planète visée ou rejointe par la propulsion
var soleil := Vector3.UP  # direction, dans le repère de la planète
var temps := 0.0
var relief: Relief
var vol: Vol
var planete: Planete
var vaisseau := Vaisseau.new()
var camera := Camera3D.new()
var tableau := Tableau.new()
var marche: Marche
var astronaute := Astronaute.new()
var decor: Decor
var a_pied := false
var survie := Survie.new()
var meteo := Meteo.new()
var eruption: Eruption
var _a_l_abri := false
var _solidite := 1.0
var _poussiere := MultiMeshInstance3D.new()
var _souffle := Vector3.ZERO  # déplacement cumulé de la poussière
var origine := Vector3.ZERO  # point de la planète placé en (0, 0, 0)
var _soleil := DirectionalLight3D.new()
var _ciel := MeshInstance3D.new()
var _ciel_mat: ShaderMaterial
var _alerte_espace := ""
var _a_presenter := false
var _balise := Node3D.new()
var _depart := Vector3.ZERO
var libre := false  # caméra tenue par la sonde
var vue_libre := Transform3D.IDENTITY
var _vue := Quaternion.IDENTITY
var _recul := Vector3(0, 9, 20)
var _sol_vue := 0.0
var _secousse := 0.0
var _distance := 4.6
var _fondu := 0.0  # passage d'une caméra à l'autre, de 1 à 0
var _vue_avant := Transform3D.IDENTITY  # en coordonnées de planète
var _t := 0.0
var _echelle := 0.7
var _plafond := 0.7
var _mesure := 0.0
var _images := 0


func _ready() -> void:
	if graine_voulue < 0:
		graine_voulue = randi() % 1000000
	systeme = Systeme.new(graine_voulue)
	for m in systeme.mondes:
		for i in Semis.SORTES:
			Flore.maille(i, m.flore[i])  # tout de suite, pour ne pas saccader en route
	for m in systeme.mondes:
		reliefs.append(Relief.new(m))
		var p := Planete.new(reliefs[-1])
		p.preparer()
		planetes.append(p)
		add_child(p)
	eruption = Eruption.new(systeme.etoile[5])
	ici = systeme.depart
	systeme.situer_climat(ici, reliefs[ici].climat, 0.0, true)
	relief = reliefs[ici]
	planete = planetes[ici]
	soleil = systeme.soleil(ici, 0.0)
	meteo.changer(relief.climat)
	vol = Vol.new(relief, relief.zone_plate(systeme.lieu_depart()))
	vol.arrive.connect(func() -> void: tableau.annoncer("Arrivée", Tableau.VERT, 1.5))
	vol.contact.connect(_au_contact)
	vol.decollage.connect(func() -> void: survie.decoller(vol.effort()))
	survie.evanoui.connect(_reveil)
	meteo.annonce.connect(func() -> void: Input.vibrate_handheld(200))
	_depart = vol.pos
	origine = vol.pos
	add_child(vaisseau)
	marche = Marche.new(relief, vol)
	marche.chute.connect(_apres_chute)
	add_child(astronaute)
	astronaute.visible = false
	decor = Decor.new(relief)
	planete.add_child(decor)
	_decor()
	camera.fov = 78.0
	camera.near = 2.0
	camera.far = 260000.0
	add_child(camera)
	camera.make_current()
	var couche := CanvasLayer.new()
	add_child(couche)
	couche.add_child(tableau)
	tableau.vol = vol
	tableau.marche = marche
	tableau.survie = survie
	tableau.meteo = meteo
	tableau.eruption = eruption
	tableau.sortir.connect(_changer.bind(true))
	tableau.monter.connect(_changer.bind(false))
	tableau.propulser.connect(_propulser)
	tableau.nouvel_univers.connect(_nouvel_univers)
	tableau.sonde.connect(_ouvrir_sonde)
	tableau.graine = systeme.graine
	_vue = vol.base.get_rotation_quaternion()
	_ambiance()
	decor.suivre(vol.pos, vol.pos, 1.0, vol, true)
	_recentrer(true)
	_afficher(0.0)


func _decor() -> void:
	_soleil.light_energy = 0.95
	_soleil.light_color = systeme.couleur.lerp(Color.WHITE, 0.55)  # l'œil s'habitue : sinon tout paraît rose sous une étoile rouge
	_soleil.shadow_enabled = true  # seul le vaisseau projette une ombre : très léger
	_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_soleil.directional_shadow_max_distance = 140.0
	add_child(_soleil)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var monde := WorldEnvironment.new()
	monde.environment = env
	add_child(monde)
	var boule := SphereMesh.new()
	boule.radius = 10.0
	boule.height = 20.0
	boule.radial_segments = 32
	boule.rings = 16
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ciel.gdshader")
	mat.render_priority = -10  # avant la poussière et les flammes
	mat.set_shader_parameter("soleil_couleur", Vector3(systeme.couleur.r, systeme.couleur.g, systeme.couleur.b))
	_ciel_mat = mat
	boule.material = mat
	_ciel.mesh = boule
	_ciel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ciel.extra_cull_margin = 16000.0
	add_child(_ciel)
	var filet := QuadMesh.new()
	var mat_p := ShaderMaterial.new()
	mat_p.shader = load("res://shaders/poussiere.gdshader")
	filet.material = mat_p
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = filet
	mm.instance_count = 1400
	_poussiere.multimesh = mm
	_poussiere.custom_aabb = AABB(Vector3.ONE * -150000.0, Vector3.ONE * 300000.0)
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_poussiere.visible = false
	add_child(_poussiere)
	# Balise au point de départ, posée à côté du vaisseau.
	var d := (_depart + vol.base.x * 14.0).normalized()
	var mat_b := StandardMaterial3D.new()
	mat_b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_b.albedo_color = Color(1.0, 0.62, 0.28)
	for t: Array in [[0.12, 5.0, 2.5], [0.55, 0.7, 5.3]]:
		var c := CylinderMesh.new()
		c.top_radius = t[0] * 0.5
		c.bottom_radius = t[0]
		c.height = t[1]
		c.radial_segments = 6
		c.material = mat_b
		var m := MeshInstance3D.new()
		m.mesh = c
		m.position.y = t[2]
		_balise.add_child(m)
	_balise.basis = Basis(Quaternion(Vector3.UP, d))
	_balise.position = d * (relief.rayon + relief.hauteur_sol(d))
	planete.add_child(_balise)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	temps += dt
	systeme.situer_climat(ici, relief.climat, temps, true)
	_climat(dt)
	var n := ceili(dt / 0.017)
	if a_pied:
		var obstacles := decor.obstacles(marche.pos, vol)
		for i in n:
			marche.pas(dt / n, obstacles)
	else:
		for i in n:
			vol.pas(dt / n)
		_naviguer(dt)
	_survivre(dt)
	_recentrer(false)
	_afficher(dt)
	_regler_finesse(dt)


func _jour(p: Vector3) -> float:
	return smoothstep(-0.16, 0.14, p.normalized().dot(soleil)) * (1.0 - 0.94 * relief.climat.eclipse(p))


## Rotation des planètes, changement de repère, propulsion.
func _naviguer(dt: float) -> void:
	if _a_presenter and vol.alt < 3500.0:
		_a_presenter = false
		tableau.presenter(relief.monde)
	if not vol.pose:
		var a := systeme.devier(ici, vol, dt)
		_vue = Quaternion(Vector3.UP, a) * _vue
		var j := systeme.plus_proche(ici, vol.pos, temps)
		if j != ici:
			_passer(j)
		var e := systeme.bornes(ici, vol, temps)
		if e != "" and e != _alerte_espace:
			tableau.annoncer(e, Tableau.ORANGE)
		_alerte_espace = e
	if not vol.propulsion:
		cible = _visee()
	if cible >= 0:
		systeme.guider(ici, cible, vol, temps)


## Planète la plus proche de l'axe du vaisseau, ou -1.
func _visee() -> int:
	if vol.alt < Reglages.PROPULSION_ALT:
		return -1
	var choix := -1
	var mieux := 0.30
	for j in planetes.size():
		if j != ici:
			var a := (-vol.base.z).angle_to(systeme.vue(ici, j, temps).origin - vol.pos)
			if a < mieux:
				mieux = a
				choix = j
	return choix


func _propulser() -> void:
	if vol.propulsion:
		vol.propulser(false)
	elif cible >= 0:
		systeme.guider(ici, cible, vol, temps)
		vol.propulser(true)


## Le vaisseau passe dans le voisinage d'une autre planète.
func _passer(j: int) -> void:
	var b := systeme.changer_repere(ici, j, vol, reliefs[j], temps)
	planete.reduire()
	planete.remove_child(decor)
	_souffle = Vector3.ZERO
	ici = j
	relief = reliefs[j]
	planete = planetes[j]
	marche.relief = relief
	planete.add_child(decor)
	decor.changer(relief)
	meteo.changer(relief.climat)
	_vue = (b * Basis(_vue)).get_rotation_quaternion()
	_fondu = 0.0
	systeme.situer_climat(ici, relief.climat, temps, true)
	soleil = relief.climat.soleil
	_ambiance()
	_recentrer(true)
	_a_presenter = true


## Couleurs de l'air de la planète où l'on est.
func _ambiance() -> void:
	RenderingServer.global_shader_parameter_set("air_rayon", relief.rayon)
	for cle: String in ["beta", "couchant", "plein"]:
		RenderingServer.global_shader_parameter_set("air_" + cle, relief.monde.fiche(cle))
	RenderingServer.global_shader_parameter_set("poussiere_jour", relief.monde.fiche("poussiere"))


## La partie quitte l'écran pendant que la sonde travaille, et reprend au même point.
func _ouvrir_sonde() -> void:
	var parent := get_parent()
	var arbre := get_tree()
	var s := Sonde.new()
	s.jeu = self
	s.fini.connect(func() -> void:
		s.queue_free()
		parent.add_child(self)
		if parent == arbre.root:
			arbre.current_scene = self
		camera.make_current()
		decor._dernier = Vector3.ZERO
		_ambiance()
		_recentrer(true))
	parent.add_child.call_deferred(s)
	parent.remove_child.call_deferred(self)


func _nouvel_univers() -> void:
	graine_voulue = randi() % 1000000
	get_tree().reload_current_scene()


## Soleil et planètes à leur place du moment.
func _astres() -> void:
	soleil = systeme.soleil(ici, temps)
	RenderingServer.global_shader_parameter_set("dir_soleil", soleil)
	_soleil.basis = Basis.looking_at(-soleil, Vector3.UP if absf(soleil.y) < 0.95 else Vector3.RIGHT)
	var s := systeme.centre_soleil(ici, temps)
	var d := maxf(s.distance_to(camera.position + origine), systeme.rayon_soleil * 1.05)
	_ciel_mat.set_shader_parameter("soleil_cos", cos(asin(systeme.rayon_soleil / d)))
	_ciel_mat.set_shader_parameter("etoiles_base", systeme.base(ici, temps))
	var reperes: Array = []
	for j in planetes.size():
		var v := Transform3D.IDENTITY if j == ici else systeme.vue(ici, j, temps)
		v.origin -= origine
		# Cachée quand elle passe derrière le soleil.
		var vers_s := s - origine - camera.position
		var vers_p := v.origin - camera.position
		planetes[j].visible = j == ici or vers_p.length() < vers_s.length() or vers_p.angle_to(vers_s) > asin(minf(systeme.rayon_soleil / d, 1.0))
		if j != ici:
			systeme.situer_climat(j, reliefs[j].climat, temps, false)
		planetes[j].situer(v, (s - origine - v.origin).normalized(), j != ici)
		if j != ici:
			planetes[j].ramasser()
			if vol.alt > Reglages.PROPULSION_ALT and not a_pied:
				reperes.append({
					"nom": systeme.mondes[j].nom, "type": systeme.mondes[j].fiche("nom"), "vise": j == cible, "lune": systeme.mondes[j].parent >= 0,
					"devant": not camera.is_position_behind(v.origin), "ecran": camera.unproject_position(v.origin),
					"distance": v.origin.distance_to(vol.pos - origine) - systeme.mondes[j].rayon,
				})
	reperes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	tableau.reperes = reperes
	_balise.visible = ici == systeme.depart


## Tempête : vent sur le joueur, voile et poussière à l'écran.
func _climat(dt: float) -> void:
	meteo.pas(dt)
	var p := marche.pos if a_pied else vol.pos
	var f := meteo.locale(p.length() - relief.rayon)
	var dir := meteo.direction(p.normalized())
	vol.vent = dir * f * meteo.rafale() * Reglages.VENT_VOL
	marche.vent = dir * f * meteo.rafale() * Reglages.VENT_PIED
	_souffle += dir * (4.0 + 22.0 * f) * dt
	var brins := 1.0 if relief.monde.anomalie == Monde.INVERSEE and f <= 0.02 and p.length() < relief.rayon + relief.haut + 60.0 else 0.0
	if brins > 0.0:
		_souffle += p.normalized() * 1.6 * dt  # ici, la poussière monte
	_poussiere.visible = f > 0.02 or brins > 0.0
	if _poussiere.visible:
		(_poussiere.multimesh.mesh as QuadMesh).material.set_shader_parameter("vent", _souffle)
		(_poussiere.multimesh.mesh as QuadMesh).material.set_shader_parameter("brins", brins)
	RenderingServer.global_shader_parameter_set("tempete", maxf(f, float(relief.monde.fiche("brume")) * (1.0 - smoothstep(150.0, 450.0, p.length() - relief.rayon))))
	RenderingServer.global_shader_parameter_set("vent_dir", dir)
	RenderingServer.global_shader_parameter_set("jour_local", _jour(p))
	RenderingServer.global_shader_parameter_set("eclipse", relief.climat.eclipse(p))
	eruption.pas(dt)
	RenderingServer.global_shader_parameter_set("flash", eruption.flash)
	RenderingServer.global_shader_parameter_set("aurore", maxf(eruption.aurore, 0.75 if relief.monde.anomalie == Monde.MAGNETIQUE else 0.0) * smoothstep(0.1, 0.6, relief.monde.pression))


func _survivre(dt: float) -> void:
	var p := marche.pos if a_pied else vol.pos
	var d := p.normalized()
	var alt := p.length() - relief.rayon
	var tempete := meteo.locale(alt)
	survie.immersion = marche.immersion if a_pied else 0.0
	survie.matiere = marche.matiere if a_pied and marche.au_sol else -1
	marche.soleil = _jour(p)
	if survie.matiere >= 0:
		survie.sol_t = relief.climat.surface(d, minf(alt, 400.0), survie.matiere)
	survie.temperature = relief.climat.air(d, minf(alt, 400.0), tempete)
	_nommer_sol()
	survie.pas(dt, a_pied, marche.manche.length(), vol, _jour(p), tempete)
	_radiations(dt)
	_degel()


## Éruption de l'étoile : à l'ombre ou à bord, rien ; au soleil, l'air protège un peu.
func _radiations(dt: float) -> void:
	_a_l_abri = not a_pied or (eruption.phase != Eruption.CALME and _a_l_ombre())
	tableau.abrite = _a_l_abri
	if eruption.flash > 0.3 and not _a_l_abri:
		survie.blesser(dt / Reglages.RADIATIONS * exp(-relief.monde.pression * 0.45), "Brûlé par l'étoile")


func _a_l_ombre() -> bool:
	var haut := marche.pos.normalized()
	var s := relief.climat.soleil
	if haut.dot(s) < 0.0 or relief.climat.eclipse(marche.pos) > 0.8:
		return true
	var tete := marche.pos + haut * 1.5
	for l: float in [3.0, 6.0, 12.0, 25.0, 50.0, 100.0, 200.0, 350.0]:
		var q := tete + s * l
		if q.length() < relief.rayon + relief.hauteur(q.normalized()) or relief.dans(q, 0.0):
			return true
	for o in decor.obstacles(marche.pos, vol):
		var c := Vector3(o.x, o.y, o.z) + haut * o.w * 0.6 - tete
		var l := c.dot(s)
		if o.w > 0.8 and l > 0.0 and (c - s * l).length() < o.w:
			return true
	return false


## Glace ou croûte sous les pieds : prévenir avant qu'elle ne cède.
func _degel() -> void:
	var m := relief.monde
	if m.liquide == Monde.SEC or m.liquide == Monde.BANQUISE:
		return
	var d := (marche.pos if a_pied else vol.pos).normalized()
	if relief.perche(marche.pos if a_pied else vol.pos):
		return
	if a_pied and relief.profondeur(d) - relief.climat.baisse(d) > 0.4:
		var x := relief.climat.solide(d)
		if x < 0.95 and x > 0.5 and _solidite >= 0.95:
			tableau.annoncer("La croûte rougeoie" if m.liquide == Monde.LAVE else "La glace craque", Tableau.ORANGE, 3.0)
			Input.vibrate_handheld(200)
		_solidite = x
	else:
		_solidite = 1.0
	if m.liquide == Monde.LAVE and vol.pose and relief.fond_vivant(vol.pos.normalized()) > 0.3:
		vol.ramener_au_sol()
		tableau.annoncer("La croûte a cédé : le vaisseau s'est déplacé", Tableau.ROUGE, 3.5)
		if not a_pied:
			_vue = vol.base.get_rotation_quaternion()


## Santé à zéro : réveil à bord (la mort définitive viendra à l'étape 6).
func _reveil(cause: String) -> void:
	if a_pied:
		a_pied = false
		tableau.a_pied = false
		astronaute.visible = false
		_soleil.directional_shadow_max_distance = 140.0
		camera.near = 2.0
		vol.gaz = 0.0
	else:
		vol.ramener_au_sol()
	_fondu = 0.0
	_vue = vol.base.get_rotation_quaternion()
	tableau.evanouir(cause)


func _apres_chute(vitesse: float) -> void:
	survie.blesser((vitesse - Reglages.CHUTE_SANS_MAL) / (Reglages.CHUTE_MORTELLE - Reglages.CHUTE_SANS_MAL), "Mauvaise chute")
	tableau.annoncer("Mauvaise chute", Tableau.ROUGE, 1.6)
	Input.vibrate_handheld(150)


## Passe du vaisseau à la marche, ou l'inverse.
func _changer(sortie: bool) -> void:
	if sortie == a_pied or (sortie and not vol.pose) or (not sortie and not marche.peut_monter()):
		return
	_vue_avant = Transform3D(camera.basis, camera.position + origine)
	_fondu = 1.0
	a_pied = sortie
	tableau.a_pied = sortie
	astronaute.visible = sortie
	_soleil.directional_shadow_max_distance = 60.0 if sortie else 140.0
	camera.near = 0.2 if sortie else 2.0
	if sortie:
		marche.sortir()
	else:
		vol.gaz = 0.0
		_vue = vol.base.get_rotation_quaternion()


func _recentrer(force: bool) -> void:
	var p := marche.pos if a_pied else vol.pos
	if force or p.distance_squared_to(origine) > 400.0 * 400.0:
		origine = p
		RenderingServer.global_shader_parameter_set("centre_planete", -origine)


func _afficher(dt: float) -> void:
	var joueur := marche.pos if a_pied else vol.pos
	var jour := _jour(joueur)
	var jour_haut := maxf(jour, smoothstep(300.0, 1200.0, vol.alt))
	vaisseau.transform = Transform3D(vol.base, vol.pos - origine)
	vaisseau.montrer(vol, jour_haut, dt)
	_secousse = move_toward(_secousse, 0.0, dt * 1.6)
	var vue := vue_libre if libre else _camera_pied(dt) if a_pied else _camera_vol(dt)
	if _fondu > 0.0:
		_fondu = maxf(_fondu - dt / 0.9, 0.0)
		vue = vue.interpolate_with(_vue_avant, smoothstep(0.0, 1.0, _fondu))
	var p := vue.origin
	camera.transform = Transform3D(vue.basis, p - origine)
	_ciel.position = camera.position
	var sol := relief.hauteur(p.normalized())
	_sol_vue = lerpf(_sol_vue, sol, 1.0 - exp(-3.0 * dt)) if dt > 0.0 else sol
	_astres()
	planete.suivre(p, _sol_vue, dt)
	decor.suivre(joueur, p, jour, vol, false, 1.5 if a_pied else 17.0)
	tableau.balise_utile = a_pied or (ici == systeme.depart and vol.alt < 2500.0)
	# Repère : le vaisseau quand on est à pied, sinon le point de départ
	var but := vol.pos if a_pied else _depart
	var q := but - origine
	tableau.balise_devant = not camera.is_position_behind(q)
	tableau.balise_ecran = camera.unproject_position(q)
	tableau.balise_distance = joueur.distance_to(but)


## Suit l'orientation du vaisseau avec un léger retard, jamais sous le sol.
func _camera_vol(dt: float) -> Transform3D:
	_vue = _vue.slerp(vol.base.get_rotation_quaternion(), 1.0 - exp(-5.5 * dt))
	var cible := Vector3(0, 9.0, 20.0) if vol.train else Vector3(0, 5.5, 20.0 + minf(vol.vit.length() * 0.012, 14.0))
	_recul = _recul.lerp(cible, 1.0 - exp(-2.0 * dt))
	var b := Basis(_vue)
	var k := 1.0
	while k > 0.35 and relief.dans(vol.pos + b * _recul * k, 1.5):
		k -= 0.1  # une île ou une arche derrière : la caméra se rapproche
	var p := _hors_du_sol(vol.pos + b * _recul * k, 2.0)
	p += b * Vector3(sin(_t * 71.0), cos(_t * 57.0), 0) * _secousse * 0.35
	return Transform3D(Basis.IDENTITY, p).looking_at(vol.pos + b * Vector3(0, 1.2, -9.0), b.y)


func _camera_pied(dt: float) -> Transform3D:
	var haut := marche.pos.normalized()
	astronaute.transform = Transform3D(Basis.looking_at(marche.corps, haut), marche.pos - haut * (marche.immersion * 0.95 + marche.enfonce) - origine)
	astronaute.montrer(marche, _jour(marche.pos), dt)
	var droite := marche.avant.cross(haut)
	var regard := marche.avant.rotated(droite, marche.hausse)
	var tete := marche.pos + haut * 1.75
	# Se rapproche si le vaisseau est entre la caméra et le joueur.
	var libre := 4.6
	while libre > 1.4 and (_dans_vaisseau(tete - regard * libre) or relief.dans(tete - regard * libre, 0.5)):
		libre -= 0.3
	_distance = libre if dt <= 0.0 else lerpf(_distance, libre, 1.0 - exp((-14.0 if libre < _distance else -3.0) * dt))
	var p := _hors_du_sol(tete - regard * _distance + haut * 0.35, 0.45)
	return Transform3D(Basis.IDENTITY, p).looking_at(tete + regard * 6.0, haut)


func _dans_vaisseau(p: Vector3) -> bool:
	var q := vol.base.inverse() * (p - vol.pos)
	if absf(q.y) > 2.4:
		return false
	var coque := absf(q.x) < 1.6 and q.z > -5.0 and q.z < 4.2
	return coque or (absf(q.x) < 4.6 and q.z > -1.4 and q.z < 3.5)


func _hors_du_sol(p: Vector3, marge: float) -> Vector3:
	var d := p.normalized()
	var mini := relief.rayon + relief.sous(p) + marge
	return d * mini if p.length() < mini else p


## Baisse la finesse de la 3D si le téléphone peine, la remonte quand il respire.
func _regler_finesse(dt: float) -> void:
	_mesure += dt
	_images += 1
	if _mesure < 2.0:
		return
	var ips := _images / _mesure
	_mesure = 0.0
	_images = 0
	var avant := _echelle
	if ips < 50.0:
		_echelle = maxf(_echelle - 0.08, 0.45)
		_plafond = _echelle + 0.04  # évite les allers-retours
	elif ips > 58.0:
		_echelle = minf(_echelle + 0.02, _plafond)
	if not is_equal_approx(avant, _echelle):
		get_viewport().scaling_3d_scale = _echelle


## Nom du sol : sous les pieds, ou sous le vaisseau quand il descend se poser.
func _nommer_sol() -> void:
	var m := -1
	if a_pied:
		m = marche.matiere
	elif vol.pose:
		m = vol.matiere
	elif vol.train and vol.alt_sol < 130.0:
		if _images % 8:
			return
		m = relief.matiere(vol.pos)
		if m < 0:
			tableau.sol = {Monde.EAU: "liquide", Monde.ACIDE: "acide", Monde.LAVE: "lave"}.get(relief.monde.liquide, "")
			return
	tableau.sol = Matiere.nom(m)


func _au_contact(resultat: String, vn: float) -> void:
	match resultat:
		"pose":
			tableau.annoncer("Posé en douceur", Tableau.VERT)
			_secousse = 0.15
		"brutal":
			tableau.annoncer("Atterrissage brutal", Tableau.ORANGE)
			_secousse = 1.0
			survie.blesser(0.12 * (float(Matiere.lire(vol.matiere, "durete")) if vol.matiere >= 0 else 1.0), "Atterrissage brutal")
			Input.vibrate_handheld(120)
		"frotte":
			tableau.annoncer("Tu frottes le sol", Tableau.ORANGE, 1.2)
			_secousse = 0.6
			Input.vibrate_handheld(60)
		"lave":
			tableau.annoncer("La lave ! Le vaisseau s'arrache de justesse", Tableau.ROUGE, 3.0)
			_secousse = 1.2
			survie.blesser(0.3, "Lave")
			Input.vibrate_handheld(300)
			_vue = vol.base.get_rotation_quaternion()
		"rate":
			tableau.annoncer("Raté (%d m/s) : on te replace" % roundi(vn), Tableau.ROUGE, 3.5)
			_secousse = 1.2
			survie.blesser(0.4, "Écrasement")
			Input.vibrate_handheld(300)
			_vue = vol.base.get_rotation_quaternion()
