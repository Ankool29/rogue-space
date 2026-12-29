class_name Eruption
extends RefCounted
## Colères de l'étoile : calme, annonce, éruption. Les naines rouges sont les plus violentes.

enum { CALME, ANNONCE, ERUPTION }

var phase := CALME
var reste := 0.0
var flash := 0.0  # 0 à 1, pendant l'éruption
var aurore := 0.0  # 0 à 1, persiste ensuite
var activite := 0.0
var _hasard := RandomNumberGenerator.new()


func _init(a: float, graine := 0) -> void:
	activite = a
	if graine:
		_hasard.seed = graine
	else:
		_hasard.randomize()
	reste = _calme() * 0.7


func _calme() -> float:
	return _hasard.randf_range(200.0, 380.0) / maxf(activite, 0.01)


func pas(dt: float) -> void:
	reste -= dt
	if reste <= 0.0:
		phase = (phase + 1) % 3
		reste = [_calme(), Reglages.ERUPTION_ANNONCE, _hasard.randf_range(12.0, 18.0)][phase]
	flash = move_toward(flash, 1.0 if phase == ERUPTION else 0.0, dt / 1.5)
	aurore = move_toward(aurore, 1.0 if phase == ERUPTION else 0.0, dt / (4.0 if phase == ERUPTION else 110.0))
