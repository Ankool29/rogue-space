class_name Decor
extends Node3D
## Affiche rochers et plantes autour du joueur : une seule passe de dessin par sorte.
## Enfant de Planete, donc en coordonnées de planète.

const CAPACITE := 3072  # places par sorte, fixes : changer instance_count en jeu bloque l'image

var relief: Relief
var _arbres: Array[Mesh] = []
var _tuiles: Dictionary = {}  # clé -> données
var _voulues: Dictionary = {}
var _multi: Array[MultiMesh] = []
var _materiaux: Array[ShaderMaterial] = []
var _dernier := Vector3.ZERO
var _tache := -1
var _resultat: Dictionary = {}


func _init(r: Relief) -> void:
	relief = r
	for f: Callable in [_champignon, _glacon, _cactus, _bulbe]:  # dans l'ordre de Monde.TYPES
		_arbres.append(f.call())
	for sorte in 3:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/decor.gdshader")
		mat.set_shader_parameter("portee", Reglages.DECOR_PORTEE)
		mat.set_shader_parameter("vent", [0.0, 0.10, 0.012][sorte])
		_materiaux.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = [_rocher, _touffe, _champignon][sorte].call()
		mm.instance_count = CAPACITE
		mm.visible_instance_count = 0
		_multi.append(mm)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = mat
		inst.custom_aabb = AABB(Vector3.ONE * -2600.0, Vector3.ONE * 5200.0)
		if sorte == Semis.TOUFFE:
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
	for i in 3:
		_multi[i].visible_instance_count = 0
		_materiaux[i].set_shader_parameter("teinte_type", r.monde.fiche("decor")[i])
	_multi[Semis.ARBRE].mesh = _arbres[r.monde.type]


## p : joueur, en coordonnées de planète. attendre = true au lancement.
func suivre(p: Vector3, oeil: Vector3, jour: float, vol: Vol, attendre := false) -> void:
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
		m.set_shader_parameter("vaisseau", vol.pos if vol.pose else Vector3.ZERO)
	if _tache >= 0 or p.distance_squared_to(_dernier) < 100.0:
		return
	_dernier = p
	_voulues = Semis.autour(relief, p.normalized(), Reglages.DECOR_PORTEE)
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
	for sorte in 3:
		var t := PackedFloat32Array()
		for d: Dictionary in _tuiles.values():
			t.append_array(d.tampons[sorte])
		var n := mini(t.size() / 16, CAPACITE)
		t.resize(CAPACITE * 16)
		_multi[sorte].buffer = t
		_multi[sorte].visible_instance_count = n


func nombre() -> int:
	return _multi[0].visible_instance_count + _multi[1].visible_instance_count + _multi[2].visible_instance_count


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


# --- Mailles ---

func _rocher() -> Mesh:
	var st := Maille.debut()
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var tours: Array = []
	for t: Array in [[-0.35, 0.85, 6], [0.25, 1.0, 6], [0.72, 0.6, 6]]:
		var a := PackedVector3Array()
		for i in t[2]:
			var an: float = (i + g.randf_range(-0.25, 0.25)) * TAU / t[2]
			var l: float = t[1] * g.randf_range(0.8, 1.1)
			a.append(Vector3(cos(an) * l, t[0] + g.randf_range(-0.1, 0.1), sin(an) * l))
		tours.append(a)
	var sommet := Vector3(0.1, 1.0, -0.05)
	for i in 6:
		var j := (i + 1) % 6
		for t in 2:
			Maille.quad(st, tours[t][i], tours[t][j], tours[t + 1][j], tours[t + 1][i], Color(0.42, 0.35, 0.42), Vector3.ZERO)
		Maille.tri(st, tours[2][i], tours[2][j], sommet, Color(0.50, 0.43, 0.48), Vector3.ZERO)
	return st.commit()


func _touffe() -> Mesh:
	var st := Maille.debut()
	for i in 6:
		var an := i * TAU / 6.0 + (0.3 if i % 2 else 0.0)
		var dir := Vector3(cos(an), 0, sin(an))
		var cote := Vector3(-dir.z, 0, dir.x) * 0.075
		var pied := dir * 0.1
		var pointe := dir * (0.42 if i % 2 else 0.28) + Vector3.UP * (0.55 if i % 2 else 0.85)
		var col := Color(0.20, 0.55, 0.42) if i % 2 else Color(0.62, 0.70, 0.30)
		var dedans := pied + Vector3.UP * 0.2
		Maille.tri(st, pied - cote, pied + cote, pointe, col, dedans + dir)
		Maille.tri(st, pied - cote, pied + cote, pointe, col * Color(0.8, 0.8, 0.8), dedans - dir)
	return st.commit()


func _champignon() -> Mesh:
	var st := Maille.debut()
	var n := 6
	var tours := [[0.0, 0.26, 0.0], [1.6, 0.15, 0.12], [3.1, 0.12, 0.30]]
	var chapeau := [[2.75, 1.45], [3.35, 1.15], [3.85, 0.45]]
	for i in n:
		var a := Vector3(cos(i * TAU / n), 0, sin(i * TAU / n))
		var b := Vector3(cos((i + 1) * TAU / n), 0, sin((i + 1) * TAU / n))
		for t in 2:
			var c0 := Vector3(tours[t][2], tours[t][0], 0)
			var c1 := Vector3(tours[t + 1][2], tours[t + 1][0], 0)
			Maille.quad(st, c0 + a * tours[t][1], c0 + b * tours[t][1], c1 + b * tours[t + 1][1], c1 + a * tours[t + 1][1], Color(0.80, 0.70, 0.62), (c0 + c1) * 0.5)
		var axe := Vector3(0.3, 0, 0)
		var coeur := axe + Vector3.UP * 3.0
		for t in 2:
			var h0: Vector3 = axe + Vector3.UP * chapeau[t][0]
			var h1: Vector3 = axe + Vector3.UP * chapeau[t + 1][0]
			Maille.quad(st, h0 + a * chapeau[t][1], h0 + b * chapeau[t][1], h1 + b * chapeau[t + 1][1], h1 + a * chapeau[t + 1][1], Color(0.83, 0.36, 0.34) if t == 0 else Color(0.90, 0.50, 0.38), coeur)
		var haut: Vector3 = axe + Vector3.UP * chapeau[2][0]
		Maille.tri(st, haut + a * 0.45, haut + b * 0.45, axe + Vector3.UP * 3.95, Color(0.95, 0.62, 0.45), coeur)
		var bord := axe + Vector3.UP * 2.75
		Maille.tri(st, bord + a * 1.45, bord + b * 1.45, axe + Vector3.UP * 3.0, Color(0.55, 0.85, 0.75, 0.0), axe + Vector3.UP * 3.6)
	return st.commit()


## Gerbe d'aiguilles de glace.
func _glacon() -> Mesh:
	var st := Maille.debut()
	for x: Array in [[0.0, 0.0, 3.4, 0.42, 0.0], [0.55, 0.2, 2.2, 0.30, 0.35], [-0.45, 0.4, 1.9, 0.28, -0.4], [0.05, -0.55, 1.5, 0.26, 0.1]]:
		var c := Vector3(x[0], 0, x[1])
		var pointe := c + Vector3(x[4] * x[2], x[2], x[1] * 0.6)
		for i in 5:
			var a: Vector3 = Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * x[3]
			var b: Vector3 = Vector3(cos((i + 1) * TAU / 5), 0, sin((i + 1) * TAU / 5)) * x[3]
			var col := Color(0.55, 0.78, 0.95) if i % 2 else Color(0.72, 0.88, 1.0)
			var milieu := c.lerp(pointe, 0.45)
			Maille.quad(st, c + a * 0.75, c + b * 0.75, milieu + b, milieu + a, col, c.lerp(pointe, 0.3))
			Maille.tri(st, milieu + a, milieu + b, pointe, col.lightened(0.25), milieu)
	return st.commit()


func _cactus() -> Mesh:
	var st := Maille.debut()
	var v := Color(0.30, 0.42, 0.26)
	Maille.tour(st, Vector3.ZERO, [[0.0, 0.26, 0.26], [0.5, 0.34, 0.34], [2.2, 0.32, 0.32], [2.7, 0.14, 0.14]], v)
	Maille.tour(st, Vector3(0.62, 0, 0), [[0.95, 0.12, 0.12], [1.15, 0.19, 0.19], [1.9, 0.18, 0.18], [2.1, 0.08, 0.08]], v.lightened(0.08))
	Maille.tour(st, Vector3(-0.58, 0, 0.1), [[0.65, 0.12, 0.12], [0.85, 0.18, 0.18], [1.45, 0.17, 0.17], [1.65, 0.08, 0.08]], v.darkened(0.08))
	Maille.prisme(st, [Vector3(-0.6, 0.95, -0.1), Vector3(0.65, 1.2, -0.1), Vector3(0.65, 1.2, 0.12), Vector3(-0.6, 0.95, 0.12)], Vector3(0, 0.12, 0), v)
	Maille.tour(st, Vector3(0, 0, 0), [[2.66, 0.10, 0.10], [2.86, 0.16, 0.16], [2.95, 0.04, 0.04]], Color(0.90, 0.35, 0.30), 5)
	return st.commit()


## Tige à bulbe lumineux.
func _bulbe() -> Mesh:
	var st := Maille.debut()
	Maille.tour(st, Vector3.ZERO, [[0.0, 0.34, 0.34], [0.5, 0.16, 0.16], [2.0, 0.10, 0.10]], Color(0.34, 0.26, 0.40), 5)
	Maille.tour(st, Vector3.ZERO, [[1.9, 0.12, 0.12], [2.25, 0.55, 0.55], [2.75, 0.62, 0.62], [3.15, 0.30, 0.30]], Color(0.62, 0.85, 0.22, 0.0))
	Maille.tour(st, Vector3.ZERO, [[3.10, 0.34, 0.34], [3.35, 0.20, 0.20], [3.7, 0.03, 0.03]], Color(0.42, 0.28, 0.48))
	return st.commit()
