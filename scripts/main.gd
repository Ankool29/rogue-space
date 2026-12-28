extends Node3D
## Assemble la planète, le vaisseau, la caméra et les commandes.
## La simulation (Vol) travaille en coordonnées de planète ; l'affichage est
## recentré sur le vaisseau (origine) pour rester précis loin du centre.

const R := Reglages.RAYON

var relief := Relief.new(Reglages.GRAINE)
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
var _poussiere := MultiMeshInstance3D.new()
var _souffle := Vector3.ZERO  # déplacement cumulé de la poussière
var origine := Vector3.ZERO  # point de la planète placé en (0, 0, 0)
var _soleil := DirectionalLight3D.new()
var _ciel := MeshInstance3D.new()
var _balise := Node3D.new()
var _depart := Vector3.ZERO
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
	vol = Vol.new(relief, relief.zone_plate(Reglages.DEPART))
	vol.contact.connect(_au_contact)
	vol.decollage.connect(survie.decoller)
	survie.evanoui.connect(_reveil)
	meteo.annonce.connect(func() -> void: Input.vibrate_handheld(200))
	_depart = vol.pos
	origine = vol.pos
	planete = Planete.new(relief)
	add_child(planete)
	add_child(vaisseau)
	marche = Marche.new(relief, vol)
	marche.chute.connect(_apres_chute)
	add_child(astronaute)
	astronaute.visible = false
	decor = Decor.new(relief)
	planete.add_child(decor)
	_decor()
	camera.fov = 78.0
	camera.near = 0.2
	camera.far = 12000.0
	add_child(camera)
	camera.make_current()
	var couche := CanvasLayer.new()
	add_child(couche)
	couche.add_child(tableau)
	tableau.vol = vol
	tableau.marche = marche
	tableau.survie = survie
	tableau.meteo = meteo
	tableau.sortir.connect(_changer.bind(true))
	tableau.monter.connect(_changer.bind(false))
	_vue = vol.base.get_rotation_quaternion()
	planete.preparer(vol.pos, vol.pos.length() - R)
	decor.suivre(vol.pos, vol.pos, 1.0, vol, true)
	_recentrer(true)
	_afficher(0.0)


func _decor() -> void:
	var dir := Reglages.SOLEIL.normalized()
	RenderingServer.global_shader_parameter_set("dir_soleil", dir)
	_soleil.basis = Basis.looking_at(-dir)
	_soleil.light_energy = 0.95
	_soleil.light_color = Color(1.0, 0.95, 0.86)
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
	_poussiere.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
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
	_balise.position = d * (R + relief.hauteur_sol(d))
	planete.add_child(_balise)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	_climat(dt)
	var n := ceili(dt / 0.017)
	if a_pied:
		var obstacles := decor.obstacles(marche.pos, vol)
		for i in n:
			marche.pas(dt / n, obstacles)
	else:
		for i in n:
			vol.pas(dt / n)
	_survivre(dt)
	_recentrer(false)
	_afficher(dt)
	_regler_finesse(dt)


static func _jour(p: Vector3) -> float:
	return smoothstep(-0.16, 0.14, p.normalized().dot(Reglages.SOLEIL.normalized()))


## Tempête : vent sur le joueur, voile et poussière à l'écran.
func _climat(dt: float) -> void:
	meteo.pas(dt)
	var p := marche.pos if a_pied else vol.pos
	var f := meteo.locale(p.length() - R)
	var dir := meteo.direction(p.normalized())
	vol.vent = dir * f * meteo.rafale() * Reglages.VENT_VOL
	marche.vent = dir * f * meteo.rafale() * Reglages.VENT_PIED
	_souffle += dir * (4.0 + 22.0 * f) * dt
	_poussiere.visible = f > 0.02
	if _poussiere.visible:
		(_poussiere.multimesh.mesh as QuadMesh).material.set_shader_parameter("vent", _souffle)
	RenderingServer.global_shader_parameter_set("tempete", f)
	RenderingServer.global_shader_parameter_set("vent_dir", dir)
	RenderingServer.global_shader_parameter_set("jour_local", _jour(p))


func _survivre(dt: float) -> void:
	var p := marche.pos if a_pied else vol.pos
	var alt := p.length() - R
	survie.pas(dt, a_pied, marche.manche.length(), vol, _jour(p), alt, meteo.locale(alt))


## Santé à zéro : réveil à bord (la mort définitive viendra à l'étape 6).
func _reveil(cause: String) -> void:
	if a_pied:
		a_pied = false
		tableau.a_pied = false
		astronaute.visible = false
		_soleil.directional_shadow_max_distance = 140.0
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
	if sortie:
		marche.sortir()
	else:
		vol.gaz = 0.0
		_vue = vol.base.get_rotation_quaternion()


func _recentrer(force: bool) -> void:
	var p := marche.pos if a_pied else vol.pos
	if force or p.distance_squared_to(origine) > 400.0 * 400.0:
		origine = p
		planete.position = -origine
		RenderingServer.global_shader_parameter_set("centre_planete", -origine)


func _afficher(dt: float) -> void:
	var joueur := marche.pos if a_pied else vol.pos
	var jour := smoothstep(-0.16, 0.14, joueur.normalized().dot(Reglages.SOLEIL.normalized()))
	var jour_haut := maxf(jour, smoothstep(300.0, 1200.0, vol.alt))
	vaisseau.transform = Transform3D(vol.base, vol.pos - origine)
	vaisseau.montrer(vol, jour_haut, dt)
	_secousse = move_toward(_secousse, 0.0, dt * 1.6)
	var vue := _camera_pied(dt) if a_pied else _camera_vol(dt)
	if _fondu > 0.0:
		_fondu = maxf(_fondu - dt / 0.9, 0.0)
		vue = vue.interpolate_with(_vue_avant, smoothstep(0.0, 1.0, _fondu))
	var p := vue.origin
	camera.transform = Transform3D(vue.basis, p - origine)
	_ciel.position = camera.position
	var sol := relief.hauteur(p.normalized())
	_sol_vue = lerpf(_sol_vue, sol, 1.0 - exp(-3.0 * dt)) if dt > 0.0 else sol
	planete.suivre(p, _sol_vue, dt)
	decor.suivre(joueur, p, jour, vol)
	# Repère : le vaisseau quand on est à pied, sinon le point de départ
	var but := vol.pos if a_pied else _depart
	var q := but - origine
	tableau.balise_devant = not camera.is_position_behind(q)
	tableau.balise_ecran = camera.unproject_position(q)
	tableau.balise_distance = joueur.distance_to(but)


## Suit l'orientation du vaisseau avec un léger retard, jamais sous le sol.
func _camera_vol(dt: float) -> Transform3D:
	_vue = _vue.slerp(vol.base.get_rotation_quaternion(), 1.0 - exp(-5.5 * dt))
	var cible := Vector3(0, 9.0, 20.0) if vol.train else Vector3(0, 5.5, 20.0 + vol.vit.length() * 0.012)
	_recul = _recul.lerp(cible, 1.0 - exp(-2.0 * dt))
	var b := Basis(_vue)
	var p := _hors_du_sol(vol.pos + b * _recul, 2.0)
	p += b * Vector3(sin(_t * 71.0), cos(_t * 57.0), 0) * _secousse * 0.35
	return Transform3D(Basis.IDENTITY, p).looking_at(vol.pos + b * Vector3(0, 1.2, -9.0), b.y)


func _camera_pied(dt: float) -> Transform3D:
	var haut := marche.pos.normalized()
	astronaute.transform = Transform3D(Basis.looking_at(marche.corps, haut), marche.pos - origine)
	astronaute.montrer(marche, smoothstep(-0.16, 0.14, haut.dot(Reglages.SOLEIL.normalized())), dt)
	var droite := marche.avant.cross(haut)
	var regard := marche.avant.rotated(droite, marche.hausse)
	var tete := marche.pos + haut * 1.75
	# Se rapproche si le vaisseau est entre la caméra et le joueur.
	var libre := 4.6
	while libre > 1.4 and _dans_vaisseau(tete - regard * libre):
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
	var mini := R + relief.hauteur_sol(d) + marge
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


func _au_contact(resultat: String, vn: float) -> void:
	match resultat:
		"pose":
			tableau.annoncer("Posé en douceur", Tableau.VERT)
			_secousse = 0.15
		"brutal":
			tableau.annoncer("Atterrissage brutal", Tableau.ORANGE)
			_secousse = 1.0
			survie.blesser(0.12, "Atterrissage brutal")
			Input.vibrate_handheld(120)
		"frotte":
			tableau.annoncer("Tu frottes le sol", Tableau.ORANGE, 1.2)
			_secousse = 0.6
			Input.vibrate_handheld(60)
		"rate":
			tableau.annoncer("Raté (%d m/s) : on te replace" % roundi(vn), Tableau.ROUGE, 3.5)
			_secousse = 1.2
			survie.blesser(0.4, "Écrasement")
			Input.vibrate_handheld(300)
			_vue = vol.base.get_rotation_quaternion()
