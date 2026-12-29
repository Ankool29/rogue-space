class_name Sonde
extends CanvasLayer
## Sonde automatique : visite des univers au hasard, photographie chaque planète, remplit un album.
## La partie en cours est mise de côté, puis reprise telle quelle.

signal fini

const DOSSIER := "user://sonde"
const PLANETES_MAX := 60
const UNIVERS_MAX := 3  # par sortie
const FOND := Color(0.04, 0.05, 0.10)

var jeu: Node  # partie mise de côté
var album: Array = []  # {nom, detail, graine, photos}
var _visite: Node
var _rappel := false
var _en_route := false
var _voile := ColorRect.new()
var _page := VBoxContainer.new()
var _liste := VBoxContainer.new()
var _defile := ScrollContainer.new()
var _titre := Label.new()
var _bas := VBoxContainer.new()
var _legende := Label.new()
var _rappeler: Button
var _grand := Control.new()
var _image := TextureRect.new()
var _texte := Label.new()
var _toutes: Array = []  # [planète, rang de photo], dans l'ordre affiché
var _vue := 0
var _glisse := 0.0


func _ready() -> void:
	layer = 20
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + "/album.json")) if FileAccess.file_exists(DOSSIER + "/album.json") else null
	album = lu if lu is Array else []
	Input.emulate_mouse_from_touch = true  # les boutons et la liste en ont besoin
	_construire()
	_remplir()


# --- Écran ---

func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = Vector2(0, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 17)
	b.focus_mode = Control.FOCUS_NONE
	for e: Array in [["normal", 0.13], ["hover", 0.13], ["pressed", 0.28]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, e[1])
		s.set_corner_radius_all(14)
		b.add_theme_stylebox_override(e[0], s)
	b.pressed.connect(action)
	return b


func _plein(c: Control, marges := Vector4.ZERO) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = marges.x
	c.offset_top = marges.y
	c.offset_right = -marges.z
	c.offset_bottom = -marges.w


func _construire() -> void:
	_voile.color = FOND
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_voile)
	_plein(_voile)
	add_child(_page)
	_plein(_page, Vector4(14, 56, 14, 28))
	_page.add_theme_constant_override("separation", 12)
	_titre.add_theme_font_size_override("font_size", 22)
	_page.add_child(_titre)
	_defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.add_child(_defile)
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_liste.add_theme_constant_override("separation", 18)
	_defile.add_child(_liste)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 10)
	rang.add_child(_bouton("Retour au jeu", _fermer))
	rang.add_child(_bouton("Envoyer la sonde", explorer))
	_page.add_child(rang)
	# Pendant l'exploration : légende et rappel, par-dessus la vue de la sonde.
	add_child(_bas)
	_bas.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bas.offset_left = 60
	_bas.offset_right = -60
	_bas.offset_top = -130
	_bas.offset_bottom = -34
	_legende.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legende.add_theme_font_size_override("font_size", 17)
	_legende.add_theme_constant_override("outline_size", 6)
	_legende.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_bas.add_child(_legende)
	_rappeler = _bouton("Rappeler la sonde", func() -> void:
		_rappel = true
		_rappeler.text = "Elle finit sa photo…")
	_bas.add_child(_rappeler)
	_bas.visible = false
	# Photo en grand
	add_child(_grand)
	_plein(_grand)
	_grand.visible = false
	_grand.gui_input.connect(_toucher_photo)
	var noir := ColorRect.new()
	noir.color = Color.BLACK
	noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grand.add_child(noir)
	_plein(noir)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grand.add_child(_image)
	_plein(_image)
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte.add_theme_font_size_override("font_size", 18)
	_texte.add_theme_constant_override("outline_size", 6)
	_texte.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_grand.add_child(_texte)
	_texte.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texte.offset_top = 56
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	r2.add_child(_bouton("Fermer", func() -> void: _grand.visible = false))
	r2.add_child(_bouton("Jouer cet univers", _aller))
	_grand.add_child(r2)
	r2.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	r2.offset_left = 20
	r2.offset_right = -20
	r2.offset_top = -84
	r2.offset_bottom = -34


## Une ligne par planète, la plus récente en haut.
func _remplir() -> void:
	for c in _liste.get_children():
		c.queue_free()
	_toutes.clear()
	_titre.text = "Album de la sonde" + ("" if album.is_empty() else " · %d planètes" % album.size())
	if album.is_empty():
		var l := Label.new()
		l.text = "Envoie la sonde : elle visite des univers au hasard et rapporte trois photos de chaque planète, de l'espace, en vol et au sol."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 17)
		_liste.add_child(l)
	for k in range(album.size() - 1, -1, -1):
		var p: Dictionary = album[k]
		var bloc := VBoxContainer.new()
		var l := Label.new()
		l.text = "%s, %s" % [p.nom, p.detail]
		l.add_theme_font_size_override("font_size", 16)
		bloc.add_child(l)
		if p.has("sols"):
			var l2 := Label.new()
			l2.text = p.sols
			l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l2.add_theme_font_size_override("font_size", 13)
			l2.modulate.a = 0.65
			bloc.add_child(l2)
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", 6)
		for i in p.photos.size():
			var t := TextureRect.new()
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.custom_minimum_size = Vector2(0, 215)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.texture = _lire("%s/%s_p.jpg" % [DOSSIER, p.photos[i]])
			t.mouse_filter = Control.MOUSE_FILTER_PASS  # la liste défile aussi sous le doigt
			t.gui_input.connect(_toucher_vignette.bind(_toutes.size()))
			_toutes.append([p, i])
			rang.add_child(t)
		bloc.add_child(rang)
		_liste.add_child(bloc)


func _lire(chemin: String) -> Texture2D:
	var i := Image.load_from_file(chemin) if FileAccess.file_exists(chemin) else null
	return ImageTexture.create_from_image(i) if i else null


var _appui := Vector2.ZERO


func _toucher_vignette(e: InputEvent, rang: int) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_appui = e.global_position
		elif e.global_position.distance_to(_appui) < 12.0:
			_montrer(rang)


## Glisser : photo suivante ou précédente.
func _toucher_photo(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_appui = e.global_position
		else:
			var dx: float = e.global_position.x - _appui.x
			if absf(dx) > 40.0:
				_montrer(clampi(_vue - int(signf(dx)), 0, _toutes.size() - 1))


func _montrer(rang: int) -> void:
	_vue = rang
	var p: Dictionary = _toutes[rang][0]
	_image.texture = _lire("%s/%s.jpg" % [DOSSIER, p.photos[_toutes[rang][1]]])
	_texte.text = "%s\n%s · univers n° %d" % [p.nom, p.detail, int(p.graine)]
	if p.has("sols"):
		_texte.text += "\nétoile %s\n%s" % [p.chimie, p.sols]
	_grand.visible = true


func _fermer() -> void:
	Input.emulate_mouse_from_touch = false
	fini.emit()


func _aller() -> void:
	var p: Dictionary = _toutes[_vue][0]
	jeu.graine_voulue = int(p.graine)
	jeu.queue_free()
	Input.emulate_mouse_from_touch = false
	get_tree().change_scene_to_file("res://main.tscn")
	queue_free()


# --- Exploration ---

## graines, seule : univers et planète imposés (essais) ; sinon au hasard.
func explorer(graines: Array = [], seule := -1) -> void:
	if _en_route:
		return
	_en_route = true
	_rappel = false
	_rappeler.text = "Rappeler la sonde"
	_page.visible = false
	_bas.visible = true
	var garde: int = jeu.graine_voulue if jeu else -1
	var classe: GDScript = load("res://scripts/main.gd")
	for k in (graines.size() if graines else UNIVERS_MAX):
		if _rappel:
			break
		_voile.visible = true
		_legende.text = "En route vers un autre univers…"
		await _images(3)
		classe.graine_voulue = graines[k] if graines else randi() % 1000000
		_visite = load("res://main.tscn").instantiate()
		add_child(_visite)
		_visite.set_process(false)
		_visite.tableau.visible = false
		_visite.tableau.set_process_input(false)
		for j in _visite.planetes.size():
			if _rappel:
				break
			if seule >= 0 and j != seule:
				continue
			await _visiter(j)
		_visite.queue_free()
		_visite = null
		await _images(2)
	classe.graine_voulue = garde
	_voile.visible = true
	_bas.visible = false
	_page.visible = true
	_en_route = false
	_remplir()
	_defile.scroll_vertical = 0


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _visiter(j: int) -> void:
	var v := _visite
	if j != v.ici:
		v._passer(j)
	v._a_presenter = false
	v.meteo.phase = Meteo.CALME
	v.meteo.reste = 1.0e9
	v.eruption.reste = 1.0e9
	var r: Relief = v.relief
	var m := r.monde
	# Un moment sans éclipse, pour y voir clair.
	v.temps = 0.0
	for k in 40:
		v.systeme.situer_climat(j, r.climat, v.temps, true)
		if r.climat.occulteur.w <= 0.0:
			break
		v.temps += 12.0
	var s: Vector3 = v.systeme.soleil(j, v.temps)
	var nom := "%s, %s" % [m.nom, ("lune " if m.parent >= 0 else "planète ") + str(m.fiche("nom"))]
	var id := "%d_%d" % [int(Time.get_unix_time_from_system()), j]
	var photos := []
	var vues := cadrer(r, s)
	for i in vues.size():
		_legende.text = "%s · photo %d sur %d" % [nom, i + 1, vues.size()]
		await _photographier(vues[i], i == 2, "%s_%d" % [id, i])
		photos.append("%s_%d" % [id, i])
	album.append({"nom": m.nom, "detail": ("lune " if m.parent >= 0 else "planète ") + str(m.fiche("nom")), "graine": v.systeme.graine, "sols": m.sols(), "chimie": Matiere.CHIMIES[m.chimie], "photos": photos})
	while album.size() > PLANETES_MAX:
		for p: String in album[0].photos:
			DirAccess.remove_absolute("%s/%s.jpg" % [DOSSIER, p])
			DirAccess.remove_absolute("%s/%s_p.jpg" % [DOSSIER, p])
		album.pop_front()
	var f := FileAccess.open(DOSSIER + "/album.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(album))


func _photographier(vue: Array, au_sol: bool, nom: String) -> void:
	var v := _visite
	var cam: Transform3D = vue[0]
	v.vol.pose = false
	v.vol.train = au_sol
	v.vol.gaz = 0.0
	v.vol.vit = Vector3.ZERO
	v.vol.pos = cam.origin
	v.vaisseau.visible = au_sol
	if au_sol:
		v.vol.pos = vue[1]
		v.vol.base = Vol._horizontale((vue[1] as Vector3).normalized(), -cam.basis.z.rotated(cam.basis.y, 0.5))
		v.vol._poser(v.vol._sous_les_pieds())
	v.vol._mesurer()
	v.vue_libre = cam
	v.libre = true
	v.systeme.situer_climat(v.ici, v.relief.climat, v.temps, true)
	v._climat(0.0)
	v._recentrer(true)
	v.decor._dernier = Vector3.ZERO
	for i in 260:
		v._climat(0.016)
		v._afficher(0.016)
		await get_tree().process_frame
		if i > 14 and not v.planete.occupee() and not v.decor.occupe():
			break
	_voile.visible = false
	for i in 4:
		v._afficher(0.016)
		await get_tree().process_frame
	_bas.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	_bas.visible = true
	im.convert(Image.FORMAT_RGB8)
	im.resize(540, int(540.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_BILINEAR)
	im.save_jpg("%s/%s.jpg" % [DOSSIER, nom], 0.86)
	var h := mini(int(540 * 1.32), im.get_height())
	im = im.get_region(Rect2i(0, (im.get_height() - h) / 2, 540, h))
	im.resize(216, int(216.0 * h / 540.0), Image.INTERPOLATE_BILINEAR)
	im.save_jpg("%s/%s_p.jpg" % [DOSSIER, nom], 0.85)
	await get_tree().create_timer(0.35).timeout  # le temps de voir


## Trois points de vue : [caméra, place du vaisseau]. Vise ce que la planète a de plus marquant.
static func cadrer(r: Relief, s: Vector3) -> Array:
	var ray := r.rayon
	var vues := []
	# Le lieu : au soleil, au sec ; étrange et accidenté de préférence.
	var lieu := s
	var mieux := -1.0e9
	for k in 1200:
		var y := 1.0 - 2.0 * (k + 0.5) / 1200.0
		var d := Vector3(cos(k * 2.399963) * sqrt(1.0 - y * y), y, sin(k * 2.399963) * sqrt(1.0 - y * y))
		var x := d.dot(s)
		if x < 0.35 or x > 0.90:
			continue
		var h := r.hauteur(d)
		if h < r.mer + 2.0:
			continue
		var note := r.etrangete(d) * 1.2 + 0.4 * sin(k * 7.0)
		var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		for q in 4:
			note += minf(absf(r.hauteur((d + a.rotated(d, q * PI / 2.0) * 90.0 / ray).normalized()) - h), 80.0) / 160.0
		if note > mieux:
			mieux = note
			lieu = d
	# Une île, une arche ou une géode proche devient le sujet.
	var sujet: Structures.Objet = null
	if r.structures:
		var pres := -1.0
		for o in r.structures.objets:
			if o != null and o.c.dot(s) > 0.35 and o.c.dot(s) < 0.93 and r.hauteur(o.c) > r.mer + 1.0:
				var note := o.c.dot(lieu) + o.taille * 0.0015
				if note > pres:
					pres = note
					sujet = o
	if sujet:
		lieu = sujet.c
	# 1. La planète entière, éclairée de trois quarts.
	var axe := s.cross(lieu)
	axe = axe.normalized() if axe.length() > 0.01 else Vector3.UP
	var d1 := s.rotated(axe, minf(s.angle_to(lieu), 0.75))
	var loin := d1 * ray * (3.3 if ray > 800.0 else 3.6)
	vues.append([_regarder(loin, Vector3.ZERO, Vector3.UP), loin])
	# 2. En vol.
	var haut := lieu
	var cap := _cap(r, lieu, s, 260.0)
	var but := lieu * (ray + r.sommet(lieu))
	var recul := 320.0
	var monte := 130.0
	if sujet:
		but = lieu * (ray + (r.structures.bornes(lieu).y + r.hauteur(lieu)) * 0.5)
		if sujet.genre == Structures.GEODE:
			but = lieu * (ray + sujet.alt + sujet.taille * 0.4)
		recul = sujet.taille * 2.6 + 50.0
		monte = sujet.taille * 0.7 + 15.0
	var p := _place(r, but - cap * recul, monte, lieu)
	if sujet:
		# Le côté d'où l'on voit le mieux, soleil plutôt dans le dos.
		var note := INF
		for k in 10:
			var c := cap.rotated(lieu, k * TAU / 10.0)
			var q := _place(r, but - c * recul, monte, lieu)
			var x := _masque(r, q, but) + 1.5 * c.dot(s)
			if sujet.genre == Structures.GEODE:  # face à l'ouverture
				var a := sujet.trou * 0.5 * TAU / sujet.n
				x += 3.0 * c.dot(sujet.u * cos(a) + sujet.v * sin(a))
			if x < note:
				note = x
				p = q
				cap = c
	vues.append([_regarder(p, but, haut), p])
	# 3. Au sol, à hauteur d'homme ou presque, le vaisseau posé sur le côté.
	var sol := lieu
	var ecart := INF
	for k in (8 if sujet else 1):
		var veut := (lieu * ray - cap.rotated(lieu, k * TAU / 8.0) * (recul * 0.6 if sujet else 60.0)).normalized()
		var x := r.zone_plate(veut)
		var y := x.distance_to(veut) * ray
		if sujet:
			y += 45.0 * _masque(r, x * (ray + r.hauteur_sol(x) + 5.0), but)
		if y < ecart - 25.0:  # de préférence du premier côté
			ecart = y
			sol = x
	haut = sol
	var vers := but - sol * (ray + r.hauteur_sol(sol))
	cap = _plat(vers, sol) if sujet or vers.length() < 400.0 else _cap(r, sol, s, 150.0)
	var pied := sol * (ray + r.hauteur_sol(sol))
	var cote := cap.cross(sol)
	var oeil := pied
	for l: float in [21.0, 16.0, 12.0, 8.5]:  # plus près si une paroi gêne
		oeil = _place(r, pied - cap * l - cote * 3.6, 4.6, sol)
		if absf(oeil.length() - pied.length()) < 8.5 and _masque(r, oeil, oeil + cap * 30.0 + sol * 3.0) + _masque(r, oeil, pied + sol * 3.0) == 0.0:
			break
	var pente := 0.10
	if sujet:
		pente = clampf((but - oeil).normalized().dot(sol), 0.0, 0.42)
	vues.append([_regarder(oeil, oeil + cap + sol * pente, haut), pied])
	return vues


## Nombre de points cachés entre l'œil et le sujet.
static func _masque(r: Relief, a: Vector3, b: Vector3) -> float:
	var n := 0.0
	for k in 12:
		var q := a.lerp(b, k / 16.0)
		if q.length() < r.rayon + r.hauteur(q.normalized()) or r.dans(q, 0.0):
			n += 1.0
	return n


static func _plat(v: Vector3, haut: Vector3) -> Vector3:
	var x := v - haut * v.dot(haut)
	return x.normalized() if x.length() > 0.001 else haut.cross(Vector3.RIGHT).normalized()


static func _regarder(oeil: Vector3, but: Vector3, haut: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, oeil).looking_at(but, haut if absf((but - oeil).normalized().dot(haut)) < 0.98 else Vector3.RIGHT)


## Remonte un point au-dessus de tout ce qui dépasse.
static func _place(r: Relief, p: Vector3, marge: float, _d: Vector3) -> Vector3:
	var d := p.normalized()
	var h := r.hauteur_sol(d)
	var e := r.sommet(d)
	return d * (r.rayon + (h if e <= h or r.structures.bornes(d).x > h + marge + 6.0 else e) + marge)


## Direction la plus intéressante : du relief devant, le soleil plutôt dans le dos.
static func _cap(r: Relief, d: Vector3, s: Vector3, portee: float) -> Vector3:
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var h := r.hauteur(d)
	var choix := a
	var mieux := -1.0e9
	for k in 12:
		var c := a.rotated(d, k * TAU / 12.0)
		var note := -0.22 * c.dot(s)
		for l: float in [0.25, 0.5, 0.8, 1.2]:
			var x := (r.sommet((d + c * portee * l / r.rayon).normalized()) - h) / (portee * l)
			note += clampf(x, -0.1, 0.5) * 0.5 if l > 0.3 else -maxf(x - 0.25, 0.0) * 3.0
		if note > mieux:
			mieux = note
			choix = c
	return choix
