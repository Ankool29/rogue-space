class_name Reglages
extends RefCounted
## Toutes les valeurs de jeu réglables. Unités : mètres, secondes, radians.

# --- Planète ---
const GRAINE := 2812
const RAYON := 1500.0
const RELIEF_MIN := -70.0
const RELIEF_MAX := 260.0
const SOLEIL := Vector3(0.62, 0.42, 0.66)  # direction fixe vers le soleil (normalisée à l'usage)
const DEPART := Vector3(0.25, 0.35, 0.9)  # zone de départ, face de jour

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
const LIMITE_ALT := 4500.0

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
