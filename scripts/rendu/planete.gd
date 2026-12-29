class_name Planete
extends Node3D
## Affiche le relief : morceaux fins près de la caméra, grossiers au loin,
## calculés en arrière-plan. La position du nœud est le centre de la planète.

const TACHES_MAX := 3
const ENVOIS_PAR_IMAGE := 3
const OUBLI := 15.0  # secondes avant de libérer un morceau inutilisé


class Morceau:
	var face: int
	var niveau: int
	var x: int
	var y: int
	var centre: Vector3  # sur la sphère de rayon moyen
	var borne: float  # rayon englobant sur cette sphère
	var enfants: Array[Morceau] = []
	var instance: MeshInstance3D
	var en_cours := false
	var perdu := false  # retiré pendant son calcul
	var vu := 0.0
	var ecart := 0.0


var relief: Relief
var nb_affiches := 0
var _racines: Array[Morceau] = []
var _materiau := ShaderMaterial.new()
var _halo := MeshInstance3D.new()
var _materiaux: Array[ShaderMaterial] = []
var _indices := Relief.indices()
var _affiches: Dictionary = {}
var _demandes: Array[Morceau] = []
var _taches: Dictionary = {}  # id de tâche -> true
var _finis: Array = []
var _verrou := Mutex.new()
var _temps := 0.0
var _image := 0
var _cam := Vector3.UP
var _cam_haut := Vector3.UP
var _angle_vu := PI


func _init(r: Relief) -> void:
	relief = r
	_materiau.shader = load("res://shaders/relief.gdshader")
	_habiller(_materiau)
	var noms := ["creux", "plaine_a", "plaine_b", "colline_a", "colline_b", "roche_a", "roche_b", "neige"]
	for i in noms.size():
		_materiau.set_shader_parameter(noms[i], r.monde.sol[i])
	_materiau.set_shader_parameter("niveaux", r.niveaux)
	_materiau.set_shader_parameter("liquide", r.monde.liquide)
	_materiau.set_shader_parameter("mer", r.mer)
	_materiau.set_shader_parameter("mer_claire", r.monde.mer_claire)
	_materiau.set_shader_parameter("mer_sombre", r.monde.mer_sombre)
	for cle: Array in [["cl_moyenne", r.monde.t_moyenne], ["cl_latitude", r.monde.t_latitude], ["cl_verrou", r.monde.t_verrou],
			["cl_jour", r.monde.t_jour], ["cl_altitude", r.monde.t_altitude], ["gel", r.monde.gel], ["givre", r.monde.givre]]:
		_materiau.set_shader_parameter(cle[0], cle[1])
	for cle: Array in [["etrange", r.monde.anomalie], ["etr_a", r.monde.etr_a], ["etr_b", r.monde.etr_b], ["etr_creux", r.monde.etr_creux],
			["etr_lueur", r.monde.etr_lueur], ["souffle", r.monde.respiration]]:
		_materiau.set_shader_parameter(cle[0], cle[1])
	var fiches := PackedVector4Array()  # éclat, motif, force du motif
	for x in r.monde.matieres:
		fiches.append(Vector4(Matiere.lire(x, "eclat"), Matiere.lire(x, "motif"), Matiere.lire(x, "force"), 0.0))
	_materiau.set_shader_parameter("matieres", fiches)
	if r.structures:
		_batir()
	if r.monde.anneau_bords != Vector2.ZERO:
		_anneaux(r.monde)
	# Halo d'air, visible quand la planète est au loin.
	var boule := SphereMesh.new()
	boule.radius = r.rayon + Reglages.ATMO_HAUT
	boule.height = boule.radius * 2.0
	boule.radial_segments = 48
	boule.rings = 24
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/halo.gdshader")
	_habiller(mat)
	boule.material = mat
	_halo.mesh = boule
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	for f in 6:
		_racines.append(_creer(f, 0, 0, 0))


func _habiller(m: ShaderMaterial) -> void:
	m.set_shader_parameter("own_rayon", relief.rayon)
	m.set_shader_parameter("own_beta", relief.monde.fiche("beta"))
	m.set_shader_parameter("own_couchant", relief.monde.fiche("couchant"))
	m.set_shader_parameter("own_plein", relief.monde.fiche("plein"))
	_materiaux.append(m)


## Îles, arches et géodes, par région.
func _batir() -> void:
	for liste: Array in relief.structures.groupes():
		var t := relief.structures.tableaux(relief, liste, (liste[0] as Structures.Objet).c * relief.rayon)
		var fond := PackedVector2Array()
		fond.resize(t.pts.size())
		var tab := []
		tab.resize(Mesh.ARRAY_MAX)
		tab[Mesh.ARRAY_VERTEX] = t.pts
		tab[Mesh.ARRAY_TEX_UV] = t.uv
		tab[Mesh.ARRAY_TEX_UV2] = fond
		tab[Mesh.ARRAY_COLOR] = t.col
		tab[Mesh.ARRAY_CUSTOM0] = t.ecart
		var maille := ArrayMesh.new()
		maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		maille.surface_set_material(0, _materiau)
		var inst := MeshInstance3D.new()
		inst.mesh = maille
		inst.position = t.centre
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end = 9000.0
		add_child(inst)


func _anneaux(m: Monde) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tours := 4
	for i in 97:
		var a := i * TAU / 96.0
		for k in tours:
			var x := k / float(tours - 1)
			st.set_uv(Vector2(x, 0.0))
			st.add_vertex(Vector3(cos(a), 0.0, sin(a)) * lerpf(m.anneau_bords.x, m.anneau_bords.y, x))
	for i in 96:
		for k in tours - 1:
			var q := i * tours + k
			for v: int in [q, q + 1, q + tours, q + 1, q + tours + 1, q + tours]:
				st.add_index(v)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/anneau.gdshader")
	mat.render_priority = -5  # après le ciel
	mat.set_shader_parameter("couleur", m.anneau)
	mat.set_shader_parameter("graine", float(m.graine % 997))
	_habiller(mat)
	var inst := MeshInstance3D.new()
	inst.mesh = st.commit()
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


## Place la planète dans le monde affiché. soleil : direction vue de son centre.
func situer(t: Transform3D, soleil: Vector3, loin: bool) -> void:
	transform = t
	var c := relief.climat
	_materiau.set_shader_parameter("cl_chaud", c.chaud)
	_materiau.set_shader_parameter("occulteur", c.occulteur)
	_materiau.set_shader_parameter("flou", c.flou)
	_materiau.set_shader_parameter("lune", c.lune)
	_materiau.set_shader_parameter("marees", relief.monde.marees)
	_halo.visible = loin and relief.monde.pression > 0.0
	for m in _materiaux:
		m.set_shader_parameter("own_centre", t.origin)
		m.set_shader_parameter("own_soleil", soleil)
		m.set_shader_parameter("lointaine", loin)


## Ne garde que la forme générale : la planète devient un astre au loin.
func reduire() -> void:
	for m: Morceau in _affiches:
		if m.instance:
			m.instance.visible = false
	_affiches.clear()
	_demandes.clear()
	for m in _racines:
		_affiches[m] = true
		m.instance.visible = true
		_vider(m)


func _vider(m: Morceau) -> void:
	for e in m.enfants:
		_vider(e)
		e.perdu = true
		if e.instance:
			e.instance.queue_free()
			e.instance = null
	m.enfants.clear()


## Termine les calculs lancés avant qu'elle ne passe au loin.
func ramasser() -> void:
	if not _taches.is_empty() or not _finis.is_empty():
		_ramasser()


func _creer(face: int, niveau: int, x: int, y: int) -> Morceau:
	var m := Morceau.new()
	m.face = face
	m.niveau = niveau
	m.x = x
	m.y = y
	var p := 2.0 / float(1 << niveau)
	m.centre = Relief.direction(face, (x + 0.5) * p - 1.0, (y + 0.5) * p - 1.0) * relief.rayon
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var coin := Relief.direction(face, (x + c.x) * p - 1.0, (y + c.y) * p - 1.0) * relief.rayon
		m.borne = maxf(m.borne, m.centre.distance_to(coin))
	return m


## Forme générale, calculée tout de suite (au lancement).
func preparer() -> void:
	for m in _racines:
		_recevoir(m, relief.morceau(m.face, m.niveau, m.x, m.y))
		m.instance.visible = true
		_affiches[m] = true


func occupee() -> bool:
	return not _taches.is_empty() or not _demandes.is_empty()


## camera : position relative au centre ; sol : altitude du relief sous la caméra.
func suivre(camera: Vector3, sol: float, dt: float) -> void:
	_temps += dt
	_image += 1
	_ramasser()
	_placer(camera, sol)
	if _image % 2 == 0:
		_choisir_tout()
	if _image % 120 == 0:
		for m in _racines:
			_oublier(m)


func _placer(camera: Vector3, sol: float) -> void:
	_cam_haut = camera.normalized()
	var h := maxf(camera.length() - relief.rayon - sol, 0.0)
	_cam = _cam_haut * (relief.rayon + h)
	_materiau.set_shader_parameter("camera_ref", _cam)
	var bas := relief.rayon + relief.bas
	_angle_vu = acos(clampf(bas / camera.length(), 0.0, 1.0)) + acos(bas / (relief.rayon + relief.haut))


func _choisir_tout() -> void:
	_demandes.clear()
	var nouveaux: Dictionary = {}
	for m in _racines:
		_choisir(m, nouveaux)
	for m: Morceau in _affiches:
		if not nouveaux.has(m) and m.instance:
			m.instance.visible = false
	for m: Morceau in nouveaux:
		m.instance.visible = true
	_affiches = nouveaux
	nb_affiches = nouveaux.size()
	_demandes.sort_custom(func(a: Morceau, b: Morceau) -> bool: return a.ecart < b.ecart)
	for m in _demandes:
		if _taches.size() >= TACHES_MAX:
			break
		m.en_cours = true
		_taches[WorkerThreadPool.add_task(_calculer.bind(m))] = true


func _choisir(m: Morceau, choisis: Dictionary) -> void:
	m.vu = _temps
	# Derrière l'horizon : ni affiché, ni détaillé.
	if _cam_haut.angle_to(m.centre) > _angle_vu + m.borne / relief.rayon * 1.1:
		return
	m.ecart = _cam.distance_to(m.centre) - m.borne
	if m.niveau < Reglages.NIVEAU_MAX and m.ecart < Reglages.PORTEE * relief.taille(m.niveau):
		if m.enfants.is_empty():
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				m.enfants.append(_creer(m.face, m.niveau + 1, m.x * 2 + c.x, m.y * 2 + c.y))
		var prets := true
		for e in m.enfants:
			e.vu = _temps
			if e.instance == null:
				prets = false
				if not e.en_cours:
					e.ecart = m.ecart
					_demandes.append(e)
		if prets:
			for e in m.enfants:
				_choisir(e, choisis)
			return
	choisis[m] = true


func _calculer(m: Morceau) -> void:
	var t := relief.morceau(m.face, m.niveau, m.x, m.y)
	_verrou.lock()
	_finis.append([m, t])
	_verrou.unlock()


func _ramasser() -> void:
	for id: int in _taches.keys():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_taches.erase(id)
	for k in ENVOIS_PAR_IMAGE:
		_verrou.lock()
		var r: Variant = _finis.pop_front()
		_verrou.unlock()
		if r == null:
			return
		_recevoir(r[0], r[1])


func _recevoir(m: Morceau, t: Dictionary) -> void:
	if m.perdu:
		return
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = t.pts
	tab[Mesh.ARRAY_TEX_UV] = t.uv
	tab[Mesh.ARRAY_CUSTOM0] = t.ecart
	tab[Mesh.ARRAY_TEX_UV2] = t.fond
	tab[Mesh.ARRAY_COLOR] = t.signe
	tab[Mesh.ARRAY_INDEX] = _indices
	var maille := ArrayMesh.new()
	maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	maille.surface_set_material(0, _materiau)
	m.instance = MeshInstance3D.new()
	m.instance.mesh = maille
	m.instance.position = t.centre
	m.instance.visible = false
	m.instance.extra_cull_margin = 12.0
	m.instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m.instance)
	m.en_cours = false


## Libère les descendants inutilisés depuis un moment.
func _oublier(m: Morceau) -> void:
	if m.enfants.is_empty():
		return
	var libre := true
	for e in m.enfants:
		_oublier(e)
		if e.en_cours or not e.enfants.is_empty() or _affiches.has(e) or _temps - e.vu < OUBLI:
			libre = false
	if libre:
		for e in m.enfants:
			if e.instance:
				e.instance.queue_free()
		m.enfants.clear()


func _exit_tree() -> void:
	for id: int in _taches.keys():
		WorkerThreadPool.wait_for_task_completion(id)
	_taches.clear()
