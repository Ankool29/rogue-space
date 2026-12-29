class_name Decor
extends Node3D
## Affiche rochers et plantes autour du joueur : une seule passe de dessin par sorte.
## Enfant de Planete, donc en coordonnées de planète.

const CAPACITES := [1024, 3072, 1536, 3072, 1536]  # places par sorte, fixes : changer instance_count en jeu bloque l'image

const VENT := [0.0, 0.10, 0.012, 0.08, 0.01]

var relief: Relief
var _tuiles: Dictionary = {}  # clé -> données
var _voulues: Dictionary = {}
var _multi: Array[MultiMesh] = []
var _materiaux: Array[ShaderMaterial] = []
var _dernier := Vector3.ZERO
var _tache := -1
var _resultat: Dictionary = {}


func _init(r: Relief) -> void:
	relief = r
	for sorte in Semis.SORTES:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/decor.gdshader")
		mat.set_shader_parameter("portee", Reglages.DECOR_PORTEE)
		_materiaux.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Flore.maille(sorte, 0)
		mm.instance_count = CAPACITES[sorte]
		mm.visible_instance_count = 0
		_multi.append(mm)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = mat
		inst.custom_aabb = AABB(Vector3.ONE * -2600.0, Vector3.ONE * 5200.0)
		if sorte == Semis.TOUFFE or sorte == Semis.TOUFFE_2:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	changer(r)


## Passe à une autre planète.
func changer(r: Relief) -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	relief = r
	_tuiles.clear()
	_voulues.clear()
	_dernier = Vector3.ZERO
	for i in Semis.SORTES:
		_multi[i].visible_instance_count = 0
		_multi[i].mesh = Flore.maille(i, r.monde.flore[i])
		var ordinaire := i >= Semis.TOUFFE_2 and r.monde.force < 2
		_materiaux[i].set_shader_parameter("vent", 0.0 if r.monde.rigide() and not ordinaire else VENT[i])
		_materiaux[i].set_shader_parameter("couleur_a", r.monde.teintes[i][0])
		_materiaux[i].set_shader_parameter("couleur_b", r.monde.teintes[i][1])


## p : joueur, en coordonnées de planète. attendre = true au lancement.
func suivre(p: Vector3, oeil: Vector3, jour: float, vol: Vol, attendre := false, degage := 17.0) -> void:
	visible = vol.alt_sol < Reglages.DECOR_ALT
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_tuiles.merge(_resultat)
		_assembler()
	if not visible:
		return
	for m in _materiaux:
		m.set_shader_parameter("oeil", oeil)
		m.set_shader_parameter("jour", jour)
		m.set_shader_parameter("degage", degage)
		m.set_shader_parameter("vaisseau", vol.pos if vol.pose else Vector3.ZERO)
	if _tache >= 0 or p.distance_squared_to(_dernier) < 100.0:
		return
	_dernier = p
	_voulues = Semis.autour(relief, p.normalized(), minf(Reglages.DECOR_PORTEE, relief.rayon * 0.4))
	var manquantes: Array = _voulues.keys().filter(func(k: Vector3i) -> bool: return not _tuiles.has(k))
	if manquantes.is_empty():
		return
	if attendre:
		_calculer(manquantes)
		_tuiles.merge(_resultat)
		_assembler()
	else:
		_tache = WorkerThreadPool.add_task(_calculer.bind(manquantes))


func _calculer(cles: Array) -> void:
	var r := {}
	for k: Vector3i in cles:
		r[k] = Semis.tuile(relief, k)
	_resultat = r


func _assembler() -> void:
	for k: Vector3i in _tuiles.keys():
		if not _voulues.has(k):
			_tuiles.erase(k)
	for sorte in Semis.SORTES:
		var t := PackedFloat32Array()
		for d: Dictionary in _tuiles.values():
			t.append_array(d.tampons[sorte])
		var n := mini(t.size() / 16, CAPACITES[sorte])
		t.resize(CAPACITES[sorte] * 16)
		_multi[sorte].buffer = t
		_multi[sorte].visible_instance_count = n


func occupe() -> bool:
	return _tache >= 0


func nombre() -> int:
	var n := 0
	for m in _multi:
		n += m.visible_instance_count
	return n


## Obstacles des tuiles voisines, sauf sous le vaisseau posé.
func obstacles(p: Vector3, vol: Vol) -> PackedVector4Array:
	var t := PackedVector4Array()
	for k: Vector3i in Semis.autour(relief, p.normalized(), 22.0):
		if _tuiles.has(k):
			for o: Vector4 in _tuiles[k].obstacles:
				var c := Vector3(o.x, o.y, o.z)
				if c.distance_squared_to(p) < 36.0 and c.distance_squared_to(vol.pos) > 56.0:
					t.append(o)
	return t


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
