class_name Survie
extends RefCounted
## Réserves du joueur et du vaisseau, toutes entre 0 et 1. Aucun affichage ici.

signal evanoui(cause: String)

var oxygene := 1.0
var chaleur := 1.0  # protection de la combinaison
var sante := 1.0
var carburant := 1.0
var temperature := 18.0  # air ambiant, en degrés
var immersion := 0.0  # part du corps dans un liquide
var _cause := ""


static func air(m: Monde, jour: float, alt: float, tempete: float) -> float:
	return lerpf(m.fiche("air_nuit"), m.fiche("air_jour"), jour) - maxf(alt, 0.0) * Reglages.AIR_ALTITUDE - tempete * Reglages.AIR_TEMPETE


## effort : 0 à l'arrêt, 1 en pleine course.
func pas(dt: float, a_pied: bool, effort: float, vol: Vol, jour: float, alt: float, tempete: float) -> void:
	var m := vol.relief.monde
	temperature = air(m, jour, minf(alt, 400.0), tempete)
	if a_pied:
		oxygene -= dt / Reglages.OXYGENE_DUREE * (1.0 + smoothstep(0.45, 1.0, effort)) * float(m.fiche("souffle"))
		if temperature < 0.0:
			chaleur += temperature * dt / Reglages.FROID
		elif temperature > Reglages.TROP_CHAUD:
			chaleur -= (temperature - Reglages.TROP_CHAUD) * dt / Reglages.CHAUD
		elif temperature > 5.0 and immersion < 0.15:
			chaleur += dt / 60.0
		if immersion > 0.15:
			match m.liquide:
				Monde.EAU:
					chaleur -= immersion * dt / Reglages.FROID_EAU
				Monde.ACIDE:
					blesser(immersion * dt / Reglages.BRULURE_ACIDE, "Rongé par l'acide")
				Monde.LAVE:
					blesser(dt / Reglages.BRULURE_LAVE, "Tombé dans la lave")
		if oxygene <= 0.0:
			blesser(dt / 15.0, "Plus d'oxygène")
		if chaleur <= 0.0:
			blesser(dt / 20.0, "Mort de froid" if temperature < 20.0 or immersion > 0.15 else "Coup de chaleur")
		if m.fiche("acide") > 0.0 and tempete > 0.2:
			blesser(tempete * float(m.fiche("acide")) * dt / Reglages.ACIDE, String(m.fiche("tempete")))
	else:
		oxygene += dt / 4.0
		chaleur += dt / 5.0
		sante += dt / 25.0
	_carburant(dt, vol, jour, tempete)
	oxygene = clampf(oxygene, 0.0, 1.0)
	chaleur = clampf(chaleur, 0.0, 1.0)
	sante = clampf(sante, 0.0, 1.0)
	if sante <= 0.0:
		oxygene = 0.5
		chaleur = 0.5
		sante = 0.5
		carburant = minf(carburant, 0.5)
		evanoui.emit(_cause)


func _carburant(dt: float, vol: Vol, jour: float, tempete: float) -> void:
	if vol.pose:
		var plein := jour * (1.0 - 0.85 * tempete) * dt / Reglages.PLEIN_SOLEIL
		if carburant < Reglages.SECOURS:
			plein = maxf(plein, dt / Reglages.PLEIN_SECOURS)  # jamais bloqué au sol
		carburant = minf(carburant + plein, 1.0)
	elif not vol.panne:
		var debit := 1.1 if vol.train or vol.propulsion else 0.2 + vol.gaz
		carburant = maxf(carburant - debit * dt / Reglages.CARBURANT_DUREE, 0.0)
	vol.panne = carburant <= 0.0
	vol.peut_decoller = carburant >= Reglages.COUT_DECOLLAGE


func decoller() -> void:
	carburant = maxf(carburant - Reglages.COUT_DECOLLAGE, 0.0)


func blesser(part: float, cause: String) -> void:
	sante -= part
	_cause = cause
