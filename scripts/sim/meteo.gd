class_name Meteo
extends RefCounted
## Cycle des tempêtes : calme, annonce, tempête, retour au calme. Aucun affichage ici.

signal annonce
signal debut
signal fin

enum { CALME, ANNONCE, TEMPETE, REPLI }

var phase := CALME
var reste := 0.0  # secondes avant la phase suivante
var force := 0.0  # 0 calme, 1 tempête violente
var sorte := 0  # rang dans Reglages.TEMPETES
var calme := 1.0  # durée des accalmies selon la planète
var _axe := Vector3.UP
var _t := 0.0
var _hasard := RandomNumberGenerator.new()


func _init(graine := 0) -> void:
	if graine:
		_hasard.seed = graine
	else:
		_hasard.randomize()
	reste = _hasard.randf_range(Reglages.CALME_MIN, Reglages.CALME_MAX) * 0.7


## Nouvelle planète : le temps y repart du calme.
func changer(m: Monde) -> void:
	calme = m.fiche("calme")
	phase = CALME
	force = 0.0
	reste = _hasard.randf_range(Reglages.CALME_MIN, Reglages.CALME_MAX) * calme


func pas(dt: float) -> void:
	_t += dt
	reste -= dt
	if reste <= 0.0:
		_suivante()
	var but := 0.0
	match phase:
		ANNONCE:
			but = 0.16 * intensite() * (1.0 - reste / Reglages.ANNONCE)
		TEMPETE:
			but = intensite()
	force = move_toward(force, but, dt / (5.0 if phase == TEMPETE else 10.0))


func intensite() -> float:
	return Reglages.TEMPETES[sorte][1]


func nom() -> String:
	return Reglages.TEMPETES[sorte][0]


func _tirer() -> void:
	var x := _hasard.randf()
	sorte = 0
	while sorte < Reglages.TEMPETES.size() - 1 and x > Reglages.TEMPETES[sorte][2]:
		x -= Reglages.TEMPETES[sorte][2]
		sorte += 1


## Accalmies : la tempête respire, entre 60 % et 100 % de sa force.
func _souffle() -> float:
	return 0.8 + 0.13 * sin(_t * 0.23) + 0.07 * sin(_t * 0.61 + 2.0)


func _suivante() -> void:
	match phase:
		CALME:
			phase = ANNONCE
			reste = Reglages.ANNONCE
			_tirer()
			_axe = Vector3(_hasard.randfn(), _hasard.randfn(), _hasard.randfn()).normalized()
			annonce.emit()
		ANNONCE:
			phase = TEMPETE
			reste = _hasard.randf_range(Reglages.TEMPETE_MIN, Reglages.TEMPETE_MAX)
			debut.emit()
		TEMPETE:
			phase = REPLI
			reste = 12.0
			fin.emit()
		REPLI:
			phase = CALME
			reste = _hasard.randf_range(Reglages.CALME_MIN, Reglages.CALME_MAX) * calme


## Part de la tempête ressentie à cette altitude : rien au-dessus des nuages de poussière.
func locale(alt: float) -> float:
	return force * _souffle() * (1.0 - smoothstep(250.0, 550.0, alt))


## Direction du vent, à l'horizontale, dans la direction « haut ».
func direction(haut: Vector3) -> Vector3:
	var v := _axe.cross(haut)
	if v.length_squared() < 0.0001:
		v = haut.cross(Vector3.RIGHT)
	return v.normalized()


## Rafales : entre 0,45 et 1.
func rafale() -> float:
	return 0.72 + 0.16 * sin(_t * 0.9) + 0.12 * sin(_t * 2.3 + 1.0)
