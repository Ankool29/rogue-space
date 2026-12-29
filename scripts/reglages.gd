class_name Reglages
extends RefCounted
## Toutes les valeurs de jeu réglables. Unités : mètres, secondes, radians.

# --- Univers ---
const GRAINE := 2812
const PART_ETRANGE := 0.22  # planètes à anomalie, en plus de celle garantie par système
const JOURNEE := 600.0  # secondes
const ANNEE := 2700.0  # à 20 km du soleil

# --- Découpage du relief ---
const CELLULES := 24  # par côté de morceau, doit être pair
const NIVEAU_MAX := 5  # mailles de 3 m au plus fin
const PORTEE := 2.4  # un morceau est découpé à moins de PORTEE x sa taille

# --- Atmosphère ---
const ATMO_HAUT := 700.0

# --- Vol ---
const GRAVITE := 14.0
const VIT_MAX_AIR := 130.0
const VIT_MAX_ESPACE := 280.0
const VIT_PORTANCE := 35.0  # en dessous, le vaisseau s'enfonce
const TANGAGE := 1.1
const LACET := 0.9

# --- Propulsion entre planètes ---
const PROPULSION_ALT := 700.0  # au-dessus de l'air
const PROPULSION_MAX := 5200.0
const ARRIVEE := 1300.0  # altitude à l'arrivée

# --- Mode atterrissage ---
const VIT_TRANSLATION := 16.0
const VIT_MONTEE := 14.0
const VIT_DESCENTE := 12.0

# --- Contact au sol ---
const PIEDS := Vector3(2.3, 1.9, 2.6)  # demi-écart en x, hauteur, demi-écart en z
const POSE_VN := 4.0
const POSE_VH := 5.0
const POSE_PENTE := 0.22  # environ 13 degrés
const BRUTAL_VN := 9.0
const BRUTAL_VH := 12.0
const BRUTAL_PENTE := 0.45  # environ 26 degrés

# --- À pied ---
const GRAVITE_PIED := 7.0
const VIT_MARCHE := 3.0
const VIT_COURSE := 7.0
const VIT_SAUT := 4.6
const PENTE_GLISSE := 0.66  # environ 38 degrés
const VIT_GLISSE := 6.0
const PORTEE_MONTER := 8.0  # distance pour remonter à bord

# --- Décor ---
const DECOR_NIVEAU := 6  # tuiles d'environ 37 m
const DECOR_PORTEE := 210.0
const DECOR_ALT := 260.0  # au-dessus, rien n'est visible
const DECOR_PAR_TUILE := 26

# --- Survie (réserves entre 0 et 1, durées en secondes) ---
const OXYGENE_DUREE := 240.0  # en marchant ; deux fois moins en courant
const AIR_TEMPETE := 40.0
const FROID := 4000.0  # à -40 degrés, la combinaison tient 100 s
const CHAUD := 2800.0  # à 64 degrés, elle tient environ 110 s
const TROP_CHAUD := 38.0
const ACIDE := 45.0  # secondes de pluie violente pour vider la santé
const CHUTE_SANS_MAL := 9.0  # vitesse d'impact, environ 6 m de haut
const CHUTE_MORTELLE := 19.0
const CARBURANT_DUREE := 540.0  # à poussée 0,8
const COUT_DECOLLAGE := 0.06
const PLEIN_SOLEIL := 150.0
const SECOURS := 0.10
const PLEIN_SECOURS := 300.0
const CRITIQUE := 0.25

# --- Tempête ---
const CALME_MIN := 150.0
const CALME_MAX := 280.0
const ANNONCE := 40.0
const TEMPETE_MIN := 55.0
const TEMPETE_MAX := 90.0
## Nom, force (froid, vent, poussière) et part des tirages.
const TEMPETES: Array = [["légère", 0.3, 0.45], ["moyenne", 0.6, 0.37], ["violente", 1.0, 0.18]]
const VENT_VOL := 6.0  # accélération
const VENT_PIED := 1.6  # vitesse de dérive

# --- Liquides, à pied ---
const NAGE := 0.45  # part de la vitesse de marche
const FROID_EAU := 40.0  # secondes pour vider la protection
const BRULURE_ACIDE := 12.0  # secondes pour vider la santé
const BRULURE_LAVE := 2.0

# --- Éruptions de l'étoile ---
const ERUPTION_ANNONCE := 15.0
const RADIATIONS := 11.0  # secondes pour vider la santé, au soleil et sans air
