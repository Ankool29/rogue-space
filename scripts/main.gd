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
var origine := Vector3.ZERO  # point de la planète placé en (0, 0, 0)
var _soleil := DirectionalLight3D.new()
var _ciel := MeshInstance3D.new()
var _balise := Node3D.new()
var _depart := Vector3.ZERO
var _vue := Quaternion.IDENTITY
var _recul := Vector3(0, 9, 20)
var _sol_vue := 0.0
var _secousse := 0.0
var _t := 0.0
var _echelle := 0.7
var _plafond := 0.7
var _mesure := 0.0
var _images := 0


func _ready() -> void:
	vol = Vol.new(relief, relief.zone_plate(Reglages.DEPART))
	vol.contact.connect(_au_contact)
	_depart = vol.pos
	origine = vol.pos
	planete = Planete.new(relief)
	add_child(planete)
	add_child(vaisseau)
	_decor()
	camera.fov = 78.0
	camera.near = 0.5
	camera.far = 12000.0
	add_child(camera)
	camera.make_current()
	var couche := CanvasLayer.new()
	add_child(couche)
	couche.add_child(tableau)
	tableau.vol = vol
	_vue = vol.base.get_rotation_quaternion()
	planete.preparer(vol.pos, vol.pos.length() - R)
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
	boule.material = mat
	_ciel.mesh = boule
	_ciel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ciel.extra_cull_margin = 16000.0
	add_child(_ciel)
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
	var n := ceili(dt / 0.017)
	for i in n:
		vol.pas(dt / n)
	_recentrer(false)
	_afficher(dt)
	_regler_finesse(dt)


func _recentrer(force: bool) -> void:
	if force or vol.pos.distance_squared_to(origine) > 400.0 * 400.0:
		origine = vol.pos
		planete.position = -origine
		RenderingServer.global_shader_parameter_set("centre_planete", -origine)


func _afficher(dt: float) -> void:
	var haut := vol.pos.normalized()
	var jour := smoothstep(-0.16, 0.14, haut.dot(Reglages.SOLEIL.normalized()))
	jour = maxf(jour, smoothstep(300.0, 1200.0, vol.alt))
	vaisseau.transform = Transform3D(vol.base, vol.pos - origine)
	vaisseau.montrer(vol, jour, dt)
	# Caméra : suit l'orientation avec un léger retard, jamais sous le sol.
	_vue = _vue.slerp(vol.base.get_rotation_quaternion(), 1.0 - exp(-5.5 * dt))
	var cible := Vector3(0, 9.0, 20.0) if vol.train else Vector3(0, 5.5, 20.0 + vol.vit.length() * 0.012)
	_recul = _recul.lerp(cible, 1.0 - exp(-2.0 * dt))
	var b := Basis(_vue)
	var p := vol.pos + b * _recul
	var sol := relief.hauteur(p.normalized())
	if p.length() < R + sol + 2.0:
		p = p.normalized() * (R + sol + 2.0)
	_secousse = move_toward(_secousse, 0.0, dt * 1.6)
	p += b * Vector3(sin(_t * 71.0), cos(_t * 57.0), 0) * _secousse * 0.35
	var vise := vol.pos + b * Vector3(0, 1.2, -9.0)
	camera.transform = Transform3D(Basis.IDENTITY, p - origine).looking_at(vise - origine, b.y)
	_ciel.position = camera.position
	_sol_vue = lerpf(_sol_vue, sol, 1.0 - exp(-3.0 * dt)) if dt > 0.0 else sol
	planete.suivre(p, _sol_vue, dt)
	# Repère du point de départ
	var q := _depart - origine
	tableau.balise_devant = not camera.is_position_behind(q)
	tableau.balise_ecran = camera.unproject_position(q)
	tableau.balise_distance = vol.pos.distance_to(_depart)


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
			Input.vibrate_handheld(120)
		"frotte":
			tableau.annoncer("Tu frottes le sol", Tableau.ORANGE, 1.2)
			_secousse = 0.6
			Input.vibrate_handheld(60)
		"rate":
			tableau.annoncer("Raté (%d m/s) : on te replace" % roundi(vn), Tableau.ROUGE, 3.5)
			_secousse = 1.2
			Input.vibrate_handheld(300)
			_vue = vol.base.get_rotation_quaternion()
