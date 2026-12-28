class_name Vaisseau
extends Node3D
## Affichage du vaisseau : coque low-poly construite par le code, pieds, flammes, phare.

const CREME := Color(0.90, 0.86, 0.78)
const ORANGE := Color(0.93, 0.42, 0.16)
const SOMBRE := Color(0.20, 0.21, 0.27)
const VERRE := Color(0.16, 0.42, 0.55)
const LUEUR := Color(1.0, 0.62, 0.28, 0.0)

var _corps := Node3D.new()
var _pieds: Array[Node3D] = []
var _flammes: Array[MeshInstance3D] = []
var _phare := SpotLight3D.new()
var _materiau := ShaderMaterial.new()
var _sortie := 1.0
var _t := 0.0


func _init() -> void:
	_materiau.shader = load("res://shaders/vaisseau.gdshader")
	add_child(_corps)
	var st := _debut()
	# Coque : sections (z, demi-largeur, haut, bas), du nez à la queue.
	var s := [[-4.6, 0.12, -0.05, -0.25], [-3.2, 0.62, 0.28, -0.45], [-1.2, 1.05, 0.62, -0.62],
		[1.2, 1.15, 0.72, -0.66], [3.0, 0.85, 0.55, -0.5]]
	for i in s.size() - 1:
		_troncon(st, s[i], s[i + 1])
	_bouchon(st, s[0], CREME, true)
	_bouchon(st, s[4], SOMBRE, false)
	# Verrière
	var v := [Vector3(0, 0.36, -3.1), Vector3(-0.5, 0.42, -2.0), Vector3(0.5, 0.42, -2.0),
		Vector3(0, 1.0, -1.7), Vector3(-0.55, 0.66, -0.7), Vector3(0.55, 0.66, -0.7)]
	for f: Array in [[0, 1, 3], [0, 3, 2], [1, 4, 3], [2, 3, 5], [3, 4, 5]]:
		_tri(st, v[f[0]], v[f[1]], v[f[2]], VERRE, Vector3(0, 0.3, -1.6))
	for c: float in [-1.0, 1.0]:
		# Aile, dérive et moteur
		_plaque(st, [Vector3(c * 0.95, 0.05, -0.8), Vector3(c * 4.1, -0.35, 1.9),
			Vector3(c * 4.1, -0.35, 2.9), Vector3(c * 0.95, 0.05, 2.5)], 0.13, CREME)
		_plaque(st, [Vector3(c * 3.45, -0.17, 1.35), Vector3(c * 4.14, -0.35, 1.93),
			Vector3(c * 4.14, -0.35, 2.94), Vector3(c * 3.45, -0.17, 2.72)], 0.18, ORANGE)
		_boite(st, Vector3(c * 1.55, 0.12, 2.2), Vector3(0.45, 0.42, 1.35), SOMBRE)
		_boite(st, Vector3(c * 1.55, 0.12, 0.8), Vector3(0.36, 0.33, 0.2), ORANGE)
		_boite(st, Vector3(c * 1.55, 0.12, 3.58), Vector3(0.3, 0.28, 0.06), LUEUR)
	_plaque_v(st, [Vector3(0, 0.6, 1.1), Vector3(0, 1.75, 2.6), Vector3(0, 1.75, 3.2), Vector3(0, 0.5, 2.9)], 0.1, ORANGE)
	_corps.add_child(_maille(st))
	# Pieds
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st = _debut()
		_boite(st, Vector3(0, -0.75, 0), Vector3(0.09, 0.72, 0.09), SOMBRE)
		_boite(st, Vector3(0, -1.46, 0), Vector3(0.32, 0.07, 0.32), ORANGE)
		var pied := Node3D.new()
		var lat := Reglages.PIEDS.x if c.y > 0 else 0.8
		pied.position = Vector3(c.x * minf(lat, 1.9), -0.37, c.y * (2.0 if c.y > 0 else 2.4))
		pied.add_child(_maille(st))
		_corps.add_child(pied)
		_pieds.append(pied)
	# Flammes
	var feu := StandardMaterial3D.new()
	feu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	feu.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	feu.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	feu.albedo_color = Color(1.0, 0.55, 0.22, 0.75)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.26
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 0
	cone.cap_bottom = false
	cone.material = feu
	for c: float in [-1.0, 1.0]:
		var f := MeshInstance3D.new()
		f.mesh = cone
		f.rotation.x = PI * 0.5
		f.position = Vector3(c * 1.55, 0.12, 3.6)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_corps.add_child(f)
		_flammes.append(f)
	_phare.position = Vector3(0, -0.6, -2.6)
	_phare.rotation.x = -0.85
	_phare.spot_range = 130.0
	_phare.spot_angle = 38.0
	_phare.light_energy = 9.0
	_phare.spot_attenuation = 0.7
	_phare.light_color = Color(1.0, 0.95, 0.85)
	_phare.visible = false
	_corps.add_child(_phare)


func montrer(vol: Vol, jour: float, dt: float) -> void:
	_t += dt
	_corps.basis = Basis(Vector3.BACK, vol.roulis) * Basis(Vector3.RIGHT, vol.assiette)
	_sortie = move_toward(_sortie, 1.0 if vol.train else 0.0, dt * 1.4)
	for p in _pieds:
		p.visible = _sortie > 0.02
		p.scale = Vector3.ONE * maxf(_sortie, 0.02)
	var poussee := 0.0
	if not vol.pose:
		poussee = 0.35 if vol.train else 0.3 + vol.gaz * 2.6
	for f in _flammes:
		f.visible = poussee > 0.0
		var l := poussee * (1.0 + 0.12 * sin(_t * 47.0))
		f.scale = Vector3(1, maxf(l, 0.01), 1)
		f.position.z = 3.6 + l * 0.5
	_materiau.set_shader_parameter("jour", jour)
	_phare.visible = jour < 0.35 and vol.alt_sol < 160.0


# --- Construction de la maille ---

func _debut() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _maille(st: SurfaceTool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _materiau
	return m


## Triangle orienté pour tourner le dos au point « dedans ».
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, dedans: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(a - dedans) < 0.0:
		n = -n
	else:
		var x := b
		b = c
		c = x
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, dedans: Vector3) -> void:
	_tri(st, a, b, c, col, dedans)
	_tri(st, a, c, d, col, dedans)


func _anneau(s: Array) -> Array[Vector3]:
	var z: float = s[0]
	var l: float = s[1]
	var h: float = s[2]
	var b: float = s[3]
	var m := (h + b) * 0.5
	return [Vector3(-l * 0.5, h, z), Vector3(l * 0.5, h, z), Vector3(l, m, z),
		Vector3(l * 0.55, b, z), Vector3(-l * 0.55, b, z), Vector3(-l, m, z)]


func _troncon(st: SurfaceTool, s0: Array, s1: Array) -> void:
	var a := _anneau(s0)
	var b := _anneau(s1)
	var dedans := Vector3(0, (s0[2] + s0[3] + s1[2] + s1[3]) * 0.25, (s0[0] + s1[0]) * 0.5)
	for i in 6:
		var j := (i + 1) % 6
		_quad(st, a[i], a[j], b[j], b[i], SOMBRE if i in [2, 3, 4] else CREME, dedans)


func _bouchon(st: SurfaceTool, s: Array, col: Color, nez: bool) -> void:
	var a := _anneau(s)
	var dedans := Vector3(0, 0, s[0] + (1.0 if nez else -1.0))
	for i in range(1, 5):
		_tri(st, a[0], a[i], a[i + 1], col, dedans)


func _prisme(st: SurfaceTool, p: Array, e: Vector3, col: Color) -> void:
	var dedans: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	_quad(st, p[0] + e, p[1] + e, p[2] + e, p[3] + e, col, dedans)
	_quad(st, p[0] - e, p[1] - e, p[2] - e, p[3] - e, col, dedans)
	for i in 4:
		var j := (i + 1) % 4
		_quad(st, p[i] - e, p[j] - e, p[j] + e, p[i] + e, col, dedans)


func _plaque(st: SurfaceTool, p: Array, ep: float, col: Color) -> void:
	_prisme(st, p, Vector3(0, ep * 0.5, 0), col)


func _plaque_v(st: SurfaceTool, p: Array, ep: float, col: Color) -> void:
	_prisme(st, p, Vector3(ep * 0.5, 0, 0), col)


func _boite(st: SurfaceTool, c: Vector3, d: Vector3, col: Color) -> void:
	_prisme(st, [c + Vector3(-d.x, 0, -d.z), c + Vector3(d.x, 0, -d.z),
		c + Vector3(d.x, 0, d.z), c + Vector3(-d.x, 0, d.z)], Vector3(0, d.y, 0), col)
