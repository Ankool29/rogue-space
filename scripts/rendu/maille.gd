class_name Maille
extends RefCounted
## Petites formes low-poly à facettes, communes au vaisseau, à l'astronaute et au décor.
## Couleur par sommet ; alpha 0 = partie lumineuse.


static func debut() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func maille(st: SurfaceTool, materiau: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = materiau
	return m


## Triangle orienté pour tourner le dos au point « dedans ».
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, dedans: Vector3) -> void:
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


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, dedans: Vector3) -> void:
	tri(st, a, b, c, col, dedans)
	tri(st, a, c, d, col, dedans)


static func prisme(st: SurfaceTool, p: Array, e: Vector3, col: Color) -> void:
	var dedans: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	quad(st, p[0] + e, p[1] + e, p[2] + e, p[3] + e, col, dedans)
	quad(st, p[0] - e, p[1] - e, p[2] - e, p[3] - e, col, dedans)
	for i in 4:
		var j := (i + 1) % 4
		quad(st, p[i] - e, p[j] - e, p[j] + e, p[i] + e, col, dedans)


static func plaque(st: SurfaceTool, p: Array, ep: float, col: Color) -> void:
	prisme(st, p, Vector3(0, ep * 0.5, 0), col)


static func plaque_v(st: SurfaceTool, p: Array, ep: float, col: Color) -> void:
	prisme(st, p, Vector3(ep * 0.5, 0, 0), col)


static func boite(st: SurfaceTool, c: Vector3, d: Vector3, col: Color) -> void:
	prisme(st, [c + Vector3(-d.x, 0, -d.z), c + Vector3(d.x, 0, -d.z),
		c + Vector3(d.x, 0, d.z), c + Vector3(-d.x, 0, d.z)], Vector3(0, d.y, 0), col)


## Volume à pans autour d'un axe vertical. profil : [hauteur, rayon en x, rayon en z], de bas en haut.
static func tour(st: SurfaceTool, c: Vector3, profil: Array, col: Color, pans := 6) -> void:
	var bas: float = profil[0][0]
	var sommet: float = profil[-1][0]
	var dedans := c + Vector3(0, (bas + sommet) * 0.5, 0)
	for i in pans:
		var a := (i + 0.5) * TAU / pans
		var b := (i + 1.5) * TAU / pans
		for k in profil.size() - 1:
			var p: Array = profil[k]
			var q: Array = profil[k + 1]
			quad(st, c + Vector3(cos(a) * p[1], p[0], sin(a) * p[2]), c + Vector3(cos(b) * p[1], p[0], sin(b) * p[2]),
				c + Vector3(cos(b) * q[1], q[0], sin(b) * q[2]), c + Vector3(cos(a) * q[1], q[0], sin(a) * q[2]), col, dedans)
		for bout: Array in [profil[0], profil[-1]]:
			tri(st, c + Vector3(cos(a) * bout[1], bout[0], sin(a) * bout[2]), c + Vector3(cos(b) * bout[1], bout[0], sin(b) * bout[2]),
				c + Vector3(0, bout[0], 0), col, dedans)
