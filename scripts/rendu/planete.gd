class_name Planete
extends Node3D
## Affiche le relief : morceaux fins près de la caméra, grossiers au loin,
## calculés en arrière-plan. La position du nœud est le centre de la planète.

const R := Reglages.RAYON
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
	var vu := 0.0
	var ecart := 0.0


var relief: Relief
var nb_affiches := 0
var _racines: Array[Morceau] = []
var _materiau := ShaderMaterial.new()
var _indices := Relief.indices()
var _affiches: Dictionary = {}
var _demandes: Array[Morceau] = []
var _taches: Dictionary = {}  # id de tâche -> true
var _finis: Array = []
var _verrou := Mutex.new()
var _temps := 0.0
var _image := 0
var _cam := Vector3.UP * R
var _cam_haut := Vector3.UP
var _angle_vu := PI


func _init(r: Relief) -> void:
	relief = r
	_materiau.shader = load("res://shaders/relief.gdshader")
	for f in 6:
		_racines.append(_creer(f, 0, 0, 0))


func _creer(face: int, niveau: int, x: int, y: int) -> Morceau:
	var m := Morceau.new()
	m.face = face
	m.niveau = niveau
	m.x = x
	m.y = y
	var p := 2.0 / float(1 << niveau)
	m.centre = Relief.direction(face, (x + 0.5) * p - 1.0, (y + 0.5) * p - 1.0) * R
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var coin := Relief.direction(face, (x + c.x) * p - 1.0, (y + c.y) * p - 1.0) * R
		m.borne = maxf(m.borne, m.centre.distance_to(coin))
	return m


## Calcule tout de suite ce qu'il faut autour de la caméra (au lancement).
func preparer(camera: Vector3, sol: float) -> void:
	_placer(camera, sol)
	for m in _racines:
		_recevoir(m, relief.morceau(m.face, m.niveau, m.x, m.y))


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
	var h := maxf(camera.length() - R - sol, 0.0)
	_cam = _cam_haut * (R + h)
	_materiau.set_shader_parameter("camera_ref", _cam)
	var bas := R + Reglages.RELIEF_MIN
	_angle_vu = acos(clampf(bas / camera.length(), 0.0, 1.0)) + acos(bas / (R + Reglages.RELIEF_MAX))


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
	if _cam_haut.angle_to(m.centre) > _angle_vu + m.borne / R * 1.1:
		return
	m.ecart = _cam.distance_to(m.centre) - m.borne
	if m.niveau < Reglages.NIVEAU_MAX and m.ecart < Reglages.PORTEE * Relief.taille(m.niveau):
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
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = t.pts
	tab[Mesh.ARRAY_TEX_UV] = t.uv
	tab[Mesh.ARRAY_CUSTOM0] = t.ecart
	tab[Mesh.ARRAY_INDEX] = _indices
	var maille := ArrayMesh.new()
	maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	maille.surface_set_material(0, _materiau)
	m.instance = MeshInstance3D.new()
	m.instance.mesh = maille
	m.instance.position = t.centre
	m.instance.visible = false
	m.instance.extra_cull_margin = 4.0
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
