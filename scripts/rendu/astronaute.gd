class_name Astronaute
extends Node3D
## Astronaute low-poly animé par le code. Origine sous les pieds, avant = -z.

const BLANC := Color(0.90, 0.88, 0.84)
const ORANGE := Color(0.95, 0.45, 0.17)
const GRIS := Color(0.34, 0.36, 0.44)
const VISIERE := Color(0.98, 0.68, 0.25)

var _materiau := ShaderMaterial.new()
var _bassin := Node3D.new()
var _torse := Node3D.new()
var _cuisses: Array[Node3D] = []
var _genoux: Array[Node3D] = []
var _bras: Array[Node3D] = []
var _coudes: Array[Node3D] = []
var _lampe := SpotLight3D.new()
var _phase := 0.0
var _vif := 0.0  # 0 immobile, 1 course
var _air := 0.0
var _t := 0.0


func _init() -> void:
	_materiau.shader = load("res://shaders/vaisseau.gdshader")
	add_child(_bassin)
	_bassin.position.y = 0.92
	_piece(_bassin, [[Vector3.ZERO, [[-0.10, 0.12, 0.10], [0.0, 0.19, 0.14], [0.13, 0.17, 0.13]], GRIS]])
	_bassin.add_child(_torse)
	_piece(_torse, [
		[Vector3.ZERO, [[0.10, 0.17, 0.13], [0.34, 0.23, 0.16], [0.52, 0.24, 0.15], [0.62, 0.13, 0.11]], BLANC],
		[Vector3(0, 0.34, -0.15), [[-0.07, 0.10, 0.03], [0.07, 0.11, 0.03]], ORANGE],
		# Sac à dos et bouteille
		[Vector3(0, 0.0, 0.22), [[0.12, 0.13, 0.08], [0.20, 0.18, 0.12], [0.50, 0.18, 0.12], [0.60, 0.12, 0.08]], GRIS],
		[Vector3(0, 0.0, 0.34), [[0.18, 0.05, 0.05], [0.24, 0.07, 0.07], [0.46, 0.07, 0.07], [0.52, 0.04, 0.04]], ORANGE],
		# Casque et visière
		[Vector3(0, 0.80, 0.0), [[-0.17, 0.11, 0.11], [-0.08, 0.18, 0.18], [0.06, 0.18, 0.18], [0.15, 0.12, 0.12], [0.18, 0.04, 0.04]], BLANC, 8],
		[Vector3(0, 0.80, -0.07), [[-0.09, 0.10, 0.09], [-0.04, 0.14, 0.13], [0.05, 0.14, 0.13], [0.10, 0.09, 0.08]], VISIERE, 8],
	])
	for c: float in [-1.0, 1.0]:
		var cuisse := _noeud(_bassin, Vector3(c * 0.10, 0, 0))
		_piece(cuisse, [[Vector3.ZERO, [[-0.45, 0.075, 0.08], [-0.20, 0.10, 0.11], [0.02, 0.09, 0.10]], BLANC]])
		var genou := _noeud(cuisse, Vector3(0, -0.43, 0))
		_piece(genou, [
			[Vector3.ZERO, [[-0.36, 0.075, 0.08], [-0.15, 0.095, 0.105], [0.04, 0.08, 0.09]], BLANC],
			[Vector3(0, 0, -0.04), [[-0.49, 0.09, 0.17], [-0.42, 0.09, 0.16], [-0.33, 0.085, 0.10]], ORANGE]])
		_cuisses.append(cuisse)
		_genoux.append(genou)
		var bras := _noeud(_torse, Vector3(c * 0.27, 0.52, 0))
		_piece(bras, [[Vector3.ZERO, [[-0.31, 0.055, 0.06], [-0.10, 0.08, 0.085], [0.05, 0.07, 0.075]], BLANC]])
		var coude := _noeud(bras, Vector3(0, -0.29, 0))
		_piece(coude, [
			[Vector3.ZERO, [[-0.24, 0.055, 0.06], [-0.10, 0.07, 0.075], [0.03, 0.055, 0.06]], BLANC],
			[Vector3.ZERO, [[-0.36, 0.035, 0.04], [-0.29, 0.06, 0.065], [-0.23, 0.055, 0.06]], ORANGE]])
		_bras.append(bras)
		_coudes.append(coude)
	_lampe.position = Vector3(0, 0.95, -0.2)
	_lampe.rotation.x = -0.28
	_lampe.spot_range = 35.0
	_lampe.spot_angle = 36.0
	_lampe.light_energy = 5.0
	_lampe.spot_attenuation = 0.8
	_lampe.light_color = Color(1.0, 0.95, 0.85)
	_torse.add_child(_lampe)


func _noeud(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


func _piece(parent: Node3D, formes: Array) -> void:
	var st := Maille.debut()
	for f: Array in formes:
		Maille.tour(st, f[0], f[1], f[2], f[3] if f.size() > 3 else 6)
	parent.add_child(Maille.maille(st, _materiau))


func montrer(m: Marche, jour: float, dt: float) -> void:
	_t += dt
	var haut := m.pos.normalized()
	var v := (m.vit - haut * m.vit.dot(haut)).length()
	var k := 1.0 - exp(-9.0 * dt)
	_vif = lerpf(_vif, 0.0 if m.glisse else clampf(v / Reglages.VIT_COURSE, 0.0, 1.0), k)
	_air = lerpf(_air, 0.0 if m.au_sol else 1.0, k)
	_phase = fmod(_phase + dt * (4.2 + v * 0.95) * (1.0 if v > 0.2 else 0.0), TAU)
	var pas := minf(_vif * 2.2, 1.0) * (1.0 - _air)
	var ampli := lerpf(0.45, 0.95, _vif) * pas
	for i in 2:
		var s := sin(_phase + PI * i)
		var c := cos(_phase + PI * i)
		_cuisses[i].rotation.x = s * ampli + _air * (0.7 if i == 0 else 0.15)
		_genoux[i].rotation.x = -maxf(0.0, c) * ampli * 1.5 - _air * 0.8 - (0.5 if m.glisse else 0.0)
		_bras[i].rotation.x = -s * ampli * 0.8 + _air * 0.5
		_bras[i].rotation.z = (-1.0 if i == 0 else 1.0) * (0.08 + _air * 0.7 + (0.8 if m.glisse else 0.0))
		_coudes[i].rotation.x = 0.2 + _vif * 1.1
	_torse.rotation.x = -_vif * 0.22 + (0.25 if m.glisse else 0.0)
	_torse.position.y = sin(_t * 1.8) * 0.006
	_bassin.position.y = 0.92 + absf(cos(_phase)) * 0.05 * pas - 0.03 * pas
	_materiau.set_shader_parameter("jour", jour)
	_lampe.visible = jour < 0.35
