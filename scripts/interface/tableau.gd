class_name Tableau
extends Control
## Commandes tactiles et instruments, tout dessiné ici : rien d'autre à l'écran.

const FOND := Color(0.03, 0.04, 0.09, 0.38)
const TRAIT := Color(1, 1, 1, 0.75)
const DOUX := Color(1, 1, 1, 0.32)
const ORANGE := Color(1.0, 0.62, 0.28)
const VERT := Color(0.50, 0.95, 0.72)
const ROUGE := Color(1.0, 0.38, 0.32)
const RAYON_MANCHE := 62.0
const HAUT_GAZ := 220.0

var vol: Vol
var balise_ecran := Vector2.ZERO  # position à l'écran du point de départ
var balise_devant := false
var balise_distance := 0.0
var _doigt_manche := -1
var _doigt_gaz := -1
var _centre := Vector2.ZERO
var _message := ""
var _couleur := VERT
var _fin := 0.0
var _t := 0.0
var _police: Font = ThemeDB.fallback_font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func annoncer(texte: String, couleur: Color, duree := 2.5) -> void:
	_message = texte
	_couleur = couleur
	_fin = _t + duree


func _repos() -> Vector2:
	return Vector2(100, size.y - 150)


func _zone_gaz() -> Rect2:
	return Rect2(size.x - 76, size.y - 90 - HAUT_GAZ, 34, HAUT_GAZ)


func _bouton_train() -> Vector2:
	return Vector2(size.x - 59, _zone_gaz().position.y - 62)


func _input(e: InputEvent) -> void:
	if vol == null:
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if not e.pressed:
			if e.index == _doigt_manche:
				_doigt_manche = -1
				vol.manche = Vector2.ZERO
			elif e.index == _doigt_gaz:
				_doigt_gaz = -1
			return
		if p.distance_to(_bouton_train()) < 40.0:
			if vol.pose:
				annoncer("Décolle d'abord : monte la poussée", TRAIT)
			else:
				vol.basculer_train()
				annoncer("Mode atterrissage" if vol.train else "Mode vol", TRAIT, 1.5)
		elif _zone_gaz().grow_individual(40, 22, 40, 60).has_point(p):
			_doigt_gaz = e.index
			_regler_gaz(p)
		elif p.x < size.x * 0.6 and p.y > size.y * 0.45 and _doigt_manche < 0:
			_doigt_manche = e.index
			_centre = p
	elif e is InputEventScreenDrag:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if e.index == _doigt_manche:
			var d := ((p - _centre) / RAYON_MANCHE).limit_length(1.0)
			d *= d.length()  # plus fin près du centre
			vol.manche = Vector2(d.x, -d.y)
		elif e.index == _doigt_gaz:
			_regler_gaz(p)


func _regler_gaz(p: Vector2) -> void:
	var z := _zone_gaz()
	var g := clampf((z.end.y - p.y) / z.size.y, 0.0, 1.0)
	if vol.train and absf(g - 0.5) < 0.05:
		g = 0.5
	vol.gaz = g


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	if vol == null:
		return
	_instruments()
	_manche()
	_gaz()
	_train()
	_balise()
	if vol.aide:
		_texte(Vector2(size.x * 0.5, 178), "Sol trop proche", 18, ROUGE)
	elif vol.alt > Reglages.LIMITE_ALT:
		_texte(Vector2(size.x * 0.5, 178), "Limite de la zone", 18, ORANGE)
	if _t < _fin:
		var c := _couleur
		c.a = clampf((_fin - _t) * 2.0, 0.0, 1.0)
		_texte(Vector2(size.x * 0.5, size.y * 0.27), _message, 24, c)
	elif vol.pose:
		_texte(Vector2(size.x * 0.5, size.y * 0.27), "Monte la poussée pour décoller", 19, TRAIT)


func _texte(p: Vector2, t: String, taille: int, c: Color) -> void:
	var l := _police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var o := p - Vector2(l * 0.5, 0)
	draw_string_outline(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 5, Color(0, 0, 0, 0.45 * c.a))
	draw_string(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)


func _instruments() -> void:
	var vv := vol.vitesse_verticale()
	var danger := vol.train and not vol.pose and vol.alt_sol < 40.0 and vv < -Reglages.POSE_VN
	var cases := [
		["altitude", _distance(maxf(vol.alt_sol, 0.0)), TRAIT],
		["vitesse", "%d m/s" % roundi(vol.vit.length()), TRAIT],
		["montée" if vv >= 0.0 else "descente", "%.1f m/s" % absf(vv), ROUGE if danger else TRAIT],
	]
	var l := 122.0
	var x0 := (size.x - l * 3.0) * 0.5
	draw_style_box(_boite(), Rect2(x0, 66, l * 3.0, 54))
	for i in 3:
		var cx := x0 + l * (i + 0.5)
		_texte(Vector2(cx, 92), cases[i][1], 20, cases[i][2])
		_texte(Vector2(cx, 111), cases[i][0], 12, Color(1, 1, 1, 0.65))
	_texte(Vector2(size.x - 34, 138), "%d ips" % Engine.get_frames_per_second(), 11, DOUX)


func _boite() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = FOND
	b.set_corner_radius_all(14)
	return b


static func _distance(m: float) -> String:
	return "%d m" % roundi(m) if m < 1000.0 else "%.1f km" % (m / 1000.0)


func _manche() -> void:
	var c := _centre if _doigt_manche >= 0 else _repos()
	draw_circle(c, RAYON_MANCHE, FOND)
	draw_arc(c, RAYON_MANCHE, 0, TAU, 48, DOUX, 1.5, true)
	for a in 4:
		var d := Vector2.UP.rotated(a * PI * 0.5)
		var n := d.orthogonal() * 5.0
		var p := c + d * (RAYON_MANCHE - 12.0)
		draw_polyline([p - n, p + d * 5.0, p + n], DOUX, 1.8, true)
	var m := Vector2(vol.manche.x, -vol.manche.y)
	if m.length() > 0.001:
		m = m.normalized() * sqrt(m.length())
	draw_circle(c + m * RAYON_MANCHE * 0.7, 21, Color(1, 1, 1, 0.5 if _doigt_manche >= 0 else 0.25))


func _gaz() -> void:
	var z := _zone_gaz()
	draw_style_box(_boite(), z)
	var y := z.end.y - vol.gaz * z.size.y
	var x := z.get_center().x
	if vol.train:
		# Milieu = vol stationnaire, au-dessus on monte, en dessous on descend.
		var m := z.get_center().y
		draw_line(Vector2(z.position.x + 4, m), Vector2(z.end.x - 4, m), VERT, 2.0)
		if absf(y - m) > 2.0:
			draw_rect(Rect2(x - 3, minf(y, m), 6, absf(y - m)), Color(ORANGE, 0.7))
		_chevron(Vector2(x, z.position.y + 14), -1.0)
		_chevron(Vector2(x, z.end.y - 14), 1.0)
	else:
		draw_rect(Rect2(x - 3, y, 6, z.end.y - y), Color(ORANGE, 0.7))
	draw_style_box(_poignee(), Rect2(z.position.x - 5, y - 8, z.size.x + 10, 16))
	_texte(Vector2(x, z.end.y + 22), "hauteur" if vol.train else "poussée", 12, Color(1, 1, 1, 0.65))


func _chevron(p: Vector2, s: float) -> void:
	draw_polyline([p + Vector2(-6, -3 * s), p + Vector2(0, 3 * s), p + Vector2(6, -3 * s)], DOUX, 2.0, true)


func _poignee() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(1, 1, 1, 0.8)
	b.set_corner_radius_all(8)
	return b


func _train() -> void:
	var c := _bouton_train()
	var col := VERT if vol.train else TRAIT
	draw_circle(c, 25, FOND)
	draw_arc(c, 25, 0, TAU, 40, Color(col, 0.6), 1.5, true)
	# Icône : vaisseau de face, pieds sortis ou rentrés.
	draw_polyline([c + Vector2(-13, -3), c + Vector2(0, -10), c + Vector2(13, -3), c + Vector2(-13, -3)], col, 2.0, true)
	if vol.train:
		for s: float in [-1.0, 1.0]:
			draw_polyline([c + Vector2(6 * s, -3), c + Vector2(9 * s, 7), c + Vector2(5 * s, 7), c + Vector2(13 * s, 7)], col, 2.0, true)
	else:
		draw_line(c + Vector2(-9, 4), c + Vector2(9, 4), col, 2.0)
	_texte(c + Vector2(0, 40), "train", 12, Color(1, 1, 1, 0.65))


func _balise() -> void:
	if vol.pose and balise_distance < 30.0:
		return
	var zone := Rect2(28, 150, size.x - 56, size.y - 560)
	var p := balise_ecran
	var dehors := not balise_devant or not zone.has_point(p)
	if dehors:
		var m := zone.get_center()
		var d := p - m
		if not balise_devant:
			d = -d
		if d.length() < 1.0:
			d = Vector2.DOWN
		var k := minf(zone.size.x * 0.5 / maxf(absf(d.x), 0.001), zone.size.y * 0.5 / maxf(absf(d.y), 0.001))
		p = m + d * k
		d = d.normalized()
		var n := d.orthogonal() * 7.0
		draw_colored_polygon([p + d * 10.0, p + n - d * 3.0, p - n - d * 3.0], ORANGE)
	else:
		draw_polyline([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0), p + Vector2(0, -8)], ORANGE, 2.0, true)
	var tp := Vector2(clampf(p.x, 60, size.x - 60), p.y + 26)
	_texte(tp, "départ " + _distance(balise_distance), 12, ORANGE)
