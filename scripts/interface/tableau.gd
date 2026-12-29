class_name Tableau
extends Control
## Commandes tactiles et instruments, tout dessiné ici : rien d'autre à l'écran.

signal sortir
signal monter
signal propulser
signal nouvel_univers
signal sonde

const FOND := Color(0.03, 0.04, 0.09, 0.38)
const TRAIT := Color(1, 1, 1, 0.75)
const DOUX := Color(1, 1, 1, 0.32)
const ORANGE := Color(1.0, 0.62, 0.28)
const VERT := Color(0.50, 0.95, 0.72)
const ROUGE := Color(1.0, 0.38, 0.32)
const RAYON_MANCHE := 62.0
const HAUT_GAZ := 220.0
const SENSIBILITE := 0.0062  # radians par point glissé

var vol: Vol
var marche: Marche
var survie: Survie
var meteo: Meteo
var eruption: Eruption
var abrite := false
var a_pied := false:
	set(v):
		a_pied = v
		_lacher()
var balise_ecran := Vector2.ZERO  # position à l'écran du but
var balise_devant := false
var balise_distance := 0.0
var balise_utile := true
var reperes: Array = []  # autres planètes, vues de l'espace
var graine := 0
var sol := ""  # nom de la matière sous les pieds ou sous le vaisseau
var _confirme := 0.0  # secondes pour confirmer un nouvel univers
var _monde: Monde
var _presente := 0.0
var _doigt_manche := -1
var _doigt_gaz := -1
var _doigt_regard := -1
var _centre := Vector2.ZERO
var _message := ""
var _couleur := VERT
var _fin := 0.0
var _noir := 0.0  # secondes d'écran noir restantes
var _cause := ""
var _douleur := 0.0
var _sante := 1.0
var _t := 0.0
var _police: Font = ThemeDB.fallback_font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func annoncer(texte: String, couleur: Color, duree := 2.5) -> void:
	_message = texte
	_couleur = couleur
	_fin = _t + duree


## Nom et danger de la planète, en approchant.
func presenter(m: Monde) -> void:
	_monde = m
	_presente = 9.0


func _vise() -> bool:
	for r: Dictionary in reperes:
		if r.vise:
			return true
	return false


func _bouton_propulsion() -> Vector2:
	return _bouton_train() - Vector2(0, 88)


func _bouton_univers() -> Vector2:
	return Vector2(size.x - 48, 182)


func _bouton_sonde() -> Vector2:
	return _bouton_univers() + Vector2(0, 84)


func evanouir(cause: String) -> void:
	_cause = cause
	_noir = 3.5
	_fin = 0.0
	_lacher()


func _repos() -> Vector2:
	return Vector2(100, size.y - 150)


func _zone_gaz() -> Rect2:
	return Rect2(size.x - 76, size.y - 90 - HAUT_GAZ, 34, HAUT_GAZ)


func _bouton_train() -> Vector2:
	return Vector2(size.x - 59, _zone_gaz().position.y - 62)


func _bouton_saut() -> Vector2:
	return Vector2(size.x - 72, size.y - 140)


func _lacher() -> void:
	_doigt_manche = -1
	_doigt_gaz = -1
	_doigt_regard = -1
	vol.manche = Vector2.ZERO
	marche.manche = Vector2.ZERO


func _diriger(v: Vector2) -> void:
	if a_pied:
		marche.manche = v
	else:
		vol.manche = v


func _input(e: InputEvent) -> void:
	if vol == null or _noir > 0.8:
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if not e.pressed:
			if e.index == _doigt_manche:
				_doigt_manche = -1
				_diriger(Vector2.ZERO)
			elif e.index == _doigt_gaz:
				_doigt_gaz = -1
			elif e.index == _doigt_regard:
				_doigt_regard = -1
			return
		if a_pied:
			_toucher_a_pied(e.index, p)
		elif (vol.propulsion or _vise()) and p.distance_to(_bouton_propulsion()) < 42.0:
			propulser.emit()
		elif vol.pose and p.distance_to(_bouton_univers()) < 36.0:
			if _confirme > 0.0:
				nouvel_univers.emit()
			else:
				_confirme = 3.0
		elif vol.pose and p.distance_to(_bouton_sonde()) < 36.0:
			sonde.emit()
		elif p.distance_to(_bouton_train()) < 40.0:
			if vol.pose:
				sortir.emit()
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
			_diriger(Vector2(d.x, -d.y))
		elif e.index == _doigt_gaz:
			_regler_gaz(p)
		elif e.index == _doigt_regard:
			marche.regarder(e.relative * SENSIBILITE)


func _toucher_a_pied(doigt: int, p: Vector2) -> void:
	if p.distance_to(_bouton_saut()) < 48.0:
		marche.saut = true
	elif marche.peut_monter() and p.distance_to(_bouton_train()) < 44.0:
		monter.emit()
	elif p.x < size.x * 0.5 and p.y > size.y * 0.45 and _doigt_manche < 0:
		_doigt_manche = doigt
		_centre = p
	elif _doigt_regard < 0:
		_doigt_regard = doigt


func _regler_gaz(p: Vector2) -> void:
	var z := _zone_gaz()
	var g := clampf((z.end.y - p.y) / z.size.y, 0.0, 1.0)
	if vol.train and absf(g - 0.5) < 0.05:
		g = 0.5
	vol.gaz = g


func _process(dt: float) -> void:
	_t += dt
	_noir = maxf(_noir - dt, 0.0)
	_confirme = maxf(_confirme - dt, 0.0)
	_presente = maxf(_presente - dt, 0.0)
	if survie:
		_douleur = move_toward(_douleur, 1.0 if survie.sante < _sante - 0.0001 else 0.0, dt * 2.0)
		_sante = survie.sante
	queue_redraw()


func _draw() -> void:
	if vol == null:
		return
	if _douleur > 0.0 or survie.sante < Reglages.CRITIQUE:
		_bords(maxf(_douleur, 0.5))
	_manche()
	_planetes()
	if balise_utile:
		_balise()
	_jauges()
	_texte(Vector2(size.x - 34, 138), "%d ips" % Engine.get_frames_per_second(), 11, DOUX)
	if sol != "":
		_texte(Vector2(size.x * 0.5, 140), sol, 15, Color(1, 1, 1, 0.85))
	if a_pied:
		_saut()
		if marche.peut_monter():
			_passage("monter", -1.0)
	else:
		_instruments()
		_gaz()
		if vol.pose:
			_passage("sortir", 1.0)
			_univers()
			_icone_sonde()
		else:
			_train()
	if _presente > 0.0:
		var c := clampf(_presente, 0.0, 1.0)
		_texte(Vector2(size.x * 0.5, size.y * 0.33), "%s, %s %s" % [_monde.nom, "lune" if _monde.parent >= 0 else "planète", _monde.fiche("nom")], 21, Color(1, 1, 1, c))
		_texte(Vector2(size.x * 0.5, size.y * 0.33 + 24), _monde.fiche("danger"), 15, Color(ORANGE, c))
		_texte(Vector2(size.x * 0.5, size.y * 0.33 + 45), _monde.pourquoi, 14, Color(1, 1, 1, 0.8 * c))
	if vol.propulsion or _vise():
		_propulsion()
	if eruption.phase == Eruption.ANNONCE:
		_alerte("Éruption de l'étoile dans %d s" % ceili(eruption.reste))
	elif eruption.phase == Eruption.ERUPTION:
		_alerte("Radiations : à l'abri" if abrite else "Radiations : mets-toi à l'ombre !")
	elif meteo.locale(vol.alt if not a_pied else 0.0) <= 0.0 and meteo.phase != Meteo.ANNONCE:
		pass
	elif vol.alt > 900.0 and not a_pied:
		pass
	elif meteo.phase == Meteo.ANNONCE:
		_alerte("%s dans %d s" % [_tempete(), ceili(meteo.reste)])
	elif meteo.phase == Meteo.TEMPETE and a_pied:
		_alerte(_tempete() if meteo.sorte == 0 else _tempete() + " : rentre")
	if a_pied:
		pass
	elif vol.panne and not vol.pose:
		_texte(Vector2(size.x * 0.5, 178), "Panne sèche : pose-toi", 18, ROUGE)
	elif vol.aide:
		_texte(Vector2(size.x * 0.5, 178), "Sol trop proche", 18, ROUGE)
	if _t < _fin:
		var c := _couleur
		c.a = clampf((_fin - _t) * 2.0, 0.0, 1.0)
		_texte(Vector2(size.x * 0.5, size.y * 0.27), _message, 24, c)
	elif vol.pose and not a_pied:
		_texte(Vector2(size.x * 0.5, size.y * 0.27), "Monte la poussée pour décoller" if vol.peut_decoller else "Réservoir vide : attends un peu", 19, TRAIT)
	if _noir > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(_noir, 0.0, 1.0)))
		if _noir > 0.8:
			_texte(size * 0.5 - Vector2(0, 20), _cause, 26, ROUGE)
			_texte(size * 0.5 + Vector2(0, 16), "Tu te réveilles à bord", 17, TRAIT)


func _texte(p: Vector2, t: String, taille: int, c: Color) -> void:
	var l := _police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var o := p - Vector2(l * 0.5, 0)
	draw_string_outline(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 5, Color(0, 0, 0, 0.45 * c.a))
	draw_string(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)


func _tempete() -> String:
	var n: String = vol.relief.monde.fiche("tempete")
	var i := meteo.nom()
	if n in ["Blizzard", "Ouragan", "Orage"]:
		i = ["léger", "moyen", "violent"][meteo.sorte]
	return n + " " + i


## Icône : une planète et des traits de vitesse.
func _propulsion() -> void:
	var c := _bouton_propulsion()
	var col := ORANGE if vol.propulsion else VERT
	_rond(c, 27, col, "arrêter" if vol.propulsion else "propulsion")
	if vol.propulsion:
		draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), col)
		return
	draw_arc(c + Vector2(7, -5), 7, 0, TAU, 24, col, 2.0, true)
	for i in 3:
		draw_line(c + Vector2(-14 + i * 4, 4 + i * 4), c + Vector2(-3 + i * 3, -2 + i * 3), col, 1.8, true)


## Icône : un soleil et ses orbites. Deux touches pour éviter l'accident.
func _univers() -> void:
	var c := _bouton_univers()
	var col := ORANGE if _confirme > 0.0 else TRAIT
	draw_circle(c, 18, FOND)
	draw_arc(c, 18, 0, TAU, 36, Color(col, 0.6), 1.4, true)
	draw_circle(c, 3.0, col)
	draw_arc(c, 7.0, 0, TAU, 24, Color(col, 0.7), 1.2, true)
	draw_arc(c, 12.0, 0, TAU, 28, Color(col, 0.5), 1.2, true)
	draw_circle(c + Vector2(5, -5), 2.2, col)
	draw_circle(c + Vector2(-11, 4), 2.6, col)
	_texte(c + Vector2(0, 33), "retouche ici" if _confirme > 0.0 else "nouvel univers", 11, col if _confirme > 0.0 else Color(1, 1, 1, 0.65))
	_texte(c + Vector2(0, 47), "n° %d" % graine, 10, DOUX)


## Icône : une sonde à deux panneaux et son objectif.
func _icone_sonde() -> void:
	var c := _bouton_sonde()
	draw_circle(c, 18, FOND)
	draw_arc(c, 18, 0, TAU, 36, Color(TRAIT, 0.45), 1.4, true)
	draw_rect(Rect2(c - Vector2(4, 5), Vector2(8, 10)), TRAIT, false, 1.5)
	draw_circle(c + Vector2(0, 1), 1.9, TRAIT)
	for s: float in [-1.0, 1.0]:
		draw_line(c + Vector2(4 * s, 0), c + Vector2(6 * s, 0), TRAIT, 1.5)
		draw_rect(Rect2(c + Vector2(9.5 * s - 3.5, -4), Vector2(7, 8)), TRAIT, false, 1.3)
	draw_line(c + Vector2(0, -5), c + Vector2(0, -9), TRAIT, 1.3)
	_texte(c + Vector2(0, 33), "sonde", 11, Color(1, 1, 1, 0.65))


## Nom et distance des planètes ; une flèche au bord quand elles sont hors champ.
func _planetes() -> void:
	var zone := Rect2(34, 150, size.x - 68, maxf(size.y - 600, 200.0))
	var pris: Array[Rect2] = []  # places déjà occupées par un nom
	for r: Dictionary in reperes:
		var col := VERT if r.vise else Color(1, 1, 1, 0.7)
		var p: Vector2 = r.ecran
		if r.devant and zone.has_point(p):
			if r.vise:
				draw_arc(p, 24, 0, TAU, 40, col, 1.6, true)
			var o := Rect2(p.x - 62, p.y + 28, 124, 34)
			for essai in 4:
				for q in pris:
					if q.intersects(o):
						o.position.y = q.end.y + 2.0
			pris.append(o)
			_texte(Vector2(p.x, o.position.y + 14), r.nom, 14, col)
			_texte(Vector2(p.x, o.position.y + 29), "%s%s · %s" % ["lune " if r.lune else "", r.type, _distance(r.distance)], 11, Color(col, 0.75))
		else:
			var m := zone.get_center()
			var d := (p - m) * (1.0 if r.devant else -1.0)
			if d.length() < 1.0:
				d = Vector2.DOWN
			p = m + d * minf(zone.size.x * 0.5 / maxf(absf(d.x), 0.001), zone.size.y * 0.5 / maxf(absf(d.y), 0.001))
			d = d.normalized()
			var n := d.orthogonal() * 5.0
			draw_colored_polygon([p + d * 8.0, p + n - d * 2.0, p - n - d * 2.0], Color(col, 0.6))
			var o := Rect2(clampf(p.x, 50, size.x - 50) - 36, p.y + 8, 72, 16)
			if not pris.any(func(q: Rect2) -> bool: return q.intersects(o)):
				pris.append(o)
				_texte(Vector2(o.get_center().x, p.y + 20), r.nom, 11, Color(col, 0.6))


## Bandeau sombre avec triangle, lisible même dans la poussière.
func _alerte(t: String) -> void:
	var l := _police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 52.0
	var r := Rect2((size.x - l) * 0.5, 190, l, 32)
	var b := _boite()
	b.bg_color = Color(0.05, 0.04, 0.05, 0.72)
	draw_style_box(b, r)
	var c := r.position + Vector2(20, 16)
	draw_polyline([c + Vector2(-8, 7), c + Vector2(0, -8), c + Vector2(8, 7), c + Vector2(-8, 7)], ORANGE, 2.0, true)
	draw_line(c + Vector2(0, -2), c + Vector2(0, 2), ORANGE, 2.0)
	draw_circle(c + Vector2(0, 4.6), 1.1, ORANGE)
	_texte(Vector2(r.get_center().x + 13, 212), t, 16, Color(1.0, 0.80, 0.58))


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


func _boite() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = FOND
	b.set_corner_radius_all(14)
	return b


static func _distance(m: float) -> String:
	return "%d m" % roundi(m) if m < 1000.0 else ("%.1f km" if m < 10000.0 else "%.0f km") % (m / 1000.0)


func _manche() -> void:
	var c := _centre if _doigt_manche >= 0 else _repos()
	draw_circle(c, RAYON_MANCHE, FOND)
	draw_arc(c, RAYON_MANCHE, 0, TAU, 48, DOUX, 1.5, true)
	for a in 4:
		var d := Vector2.UP.rotated(a * PI * 0.5)
		var n := d.orthogonal() * 5.0
		var p := c + d * (RAYON_MANCHE - 12.0)
		draw_polyline([p - n, p + d * 5.0, p + n], DOUX, 1.8, true)
	var ordre := marche.manche if a_pied else vol.manche
	var m := Vector2(ordre.x, -ordre.y)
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


func _rond(c: Vector2, rayon: float, col: Color, nom: String) -> void:
	draw_circle(c, rayon, FOND)
	draw_arc(c, rayon, 0, TAU, 40, Color(col, 0.6), 1.5, true)
	_texte(c + Vector2(0, rayon + 15), nom, 12, Color(1, 1, 1, 0.65))


func _bonhomme(c: Vector2, col: Color) -> void:
	draw_circle(c + Vector2(0, -9), 3.2, col)
	draw_line(c + Vector2(0, -5), c + Vector2(0, 3), col, 2.0, true)
	draw_polyline([c + Vector2(-5, 1), c + Vector2(0, -3), c + Vector2(5, 1)], col, 2.0, true)
	draw_polyline([c + Vector2(-4, 10), c + Vector2(0, 3), c + Vector2(4, 10)], col, 2.0, true)


## Icône : un astronaute, une flèche, le vaisseau. sens = 1 pour sortir, -1 pour monter.
func _passage(nom: String, sens: float) -> void:
	var c := _bouton_train()
	_rond(c, 25, VERT, nom)
	_bonhomme(c + Vector2(-10, 0), VERT)
	var v := c + Vector2(11, 0)
	draw_polyline([v + Vector2(-7, 5), v + Vector2(0, -8), v + Vector2(7, 5), v + Vector2(-7, 5)], VERT, 2.0, true)
	var f := c + Vector2(0, 15)
	draw_line(f + Vector2(-6, 0), f + Vector2(6, 0), VERT, 1.8, true)
	draw_polyline([f + Vector2(-2 * sens, -4), f + Vector2(-6 * sens, 0), f + Vector2(-2 * sens, 4)], VERT, 1.8, true)


func _saut() -> void:
	var c := _bouton_saut()
	_rond(c, 31, TRAIT, "saut")
	_bonhomme(c + Vector2(0, -3), TRAIT)
	draw_polyline([c + Vector2(-7, 18), c + Vector2(0, 13), c + Vector2(7, 18)], TRAIT, 2.0, true)


func _balise() -> void:
	if (vol.pose and balise_distance < 30.0 and not a_pied) or (a_pied and balise_distance < 12.0):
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
	_texte(tp, ("vaisseau " if a_pied else "départ ") + _distance(balise_distance), 12, ORANGE)


# --- Survie ---

## Petites jauges rondes, en colonne en haut à gauche. Critique : plus grosse, rouge, nommée.
func _jauges() -> void:
	var y := 158.0
	if a_pied or survie.oxygene < 0.99:
		y = _jauge(y, survie.oxygene, "oxygène", _icone_oxygene)
	if a_pied or survie.chaleur < 0.99:
		y = _jauge(y, survie.chaleur, "froid" if survie.temperature < 20.0 else "chaleur", _icone_chaleur, "%d°" % roundi(survie.temperature) if a_pied else "")
	if not a_pied:
		y = _jauge(y, survie.carburant, "carburant", _icone_carburant)
	if survie.sante < 0.99:
		_jauge(y, survie.sante, "santé", _icone_sante)


func _jauge(y: float, v: float, nom: String, icone: Callable, detail := "") -> float:
	var critique := v < Reglages.CRITIQUE
	var col := TRAIT
	var r := 15.0
	if critique:
		var bat := 0.5 + 0.5 * sin(_t * 6.0)
		col = ROUGE.lerp(Color(1.0, 0.75, 0.7), bat * 0.5)
		r = 18.5 + bat * 1.5
	elif v < 0.5:
		col = ORANGE
	var c := Vector2(36, y)
	draw_circle(c, r, FOND)
	draw_arc(c, r, 0, TAU, 36, Color(1, 1, 1, 0.16), 3.0, true)
	if v > 0.005:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * v, 36, col, 3.0, true)
	icone.call(c, col)
	var t := nom if critique else detail
	if t != "":
		var o := c + Vector2(r + 8, 5)
		draw_string_outline(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.45))
		draw_string(_police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	return y + 42.0


func _icone_oxygene(c: Vector2, col: Color) -> void:
	draw_arc(c + Vector2(-3, 1), 4.2, 0, TAU, 20, col, 1.8, true)
	draw_arc(c + Vector2(4, 3), 2.3, 0, TAU, 14, col, 1.6, true)
	draw_arc(c + Vector2(3, -5), 1.6, 0, TAU, 12, col, 1.4, true)


func _icone_chaleur(c: Vector2, col: Color) -> void:
	draw_line(c + Vector2(0, -7), c + Vector2(0, 4), col, 2.6, true)
	draw_circle(c + Vector2(0, 5), 3.4, col)
	for i in 3:
		draw_line(c + Vector2(3.5, -6 + i * 3), c + Vector2(6, -6 + i * 3), col, 1.2)


func _icone_carburant(c: Vector2, col: Color) -> void:
	draw_colored_polygon([c + Vector2(0, -8), c + Vector2(4.6, 0), c + Vector2(4.8, 3), c + Vector2(2.8, 6),
		c + Vector2(0, 7), c + Vector2(-2.8, 6), c + Vector2(-4.8, 3), c + Vector2(-4.6, 0)], col)


func _icone_sante(c: Vector2, col: Color) -> void:
	draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), col, 3.4)
	draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 3.4)


## Bords rouges quand on se blesse.
func _bords(force: float) -> void:
	var fort := Color(0.9, 0.08, 0.05, 0.38 * force)
	var nul := Color(0.9, 0.08, 0.05, 0.0)
	var l := 70.0
	var a := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var b := [Vector2(l, l), Vector2(size.x - l, l), size - Vector2(l, l), Vector2(l, size.y - l)]
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon([a[i], a[j], b[j], b[i]], [fort, fort, nul, nul])
