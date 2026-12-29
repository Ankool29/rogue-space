# Rogue Space

Roguelike spatial pour Android (exploration, vol, survie, mort définitive), en portrait.
Godot **4.8-stable**, rendu Mobile, GDScript. Le joueur développe et teste uniquement depuis son téléphone (Galaxy S25 Ultra), en français.

## Façon de travailler
- Skill Ponytail. Aucun code sans cahier d'étape validé (`docs/ETAPE*.md`), une seule étape à la fois.
- Lecture ciblée, réponses courtes, commentaires et textes en français.
- Défauts mineurs repérés : `docs/A_CORRIGER.md`. Idées hors étape : `docs/CONCEPTION.md`, « Plus tard ».
- Pas de PixelLab : tout le visuel est low-poly et construit par le code.

## Architecture
- `scripts/reglages.gd` : toutes les valeurs de jeu.
- `scripts/sim/monde.gd` : fiche d'une planète, déduite de causes tirées au sort (éclairement, masse, eau, gaz, volcanisme, rotation) ; `Monde.new(causes, graine)`, le type n'est qu'un constat final. Lois : `docs/ETAPE5.md`.
- `scripts/sim/matiere.gd` : les 30 sols, une ligne de propriétés chacun, et leurs chances selon la chimie de l'étoile et le climat. `relief.matiere(p)` donne celle d'un point ; mêmes règles de lieu que `relief.gdshader`. Lois : `docs/ETAPE7.md`.
- `scripts/sim/systeme.gd` : soleil, orbites, rotation, changement de repère, guidage de la propulsion.
- `scripts/sim/climat.gd` : température locale, gel et dégel, éclipses, marées, vent, pesanteur (`relief.climat`). `eruption.gd` : colères de l'étoile.
- `scripts/sim/relief.gd` : forme de la planète depuis une graine, tableaux des morceaux, sol de contact.
- `scripts/sim/anomalie.gd` : relief étrange (magnétique, cristalline, fractale, vivante, pesanteur inversée) posé sur le relief ordinaire ; `alveoles.gd` : réseau hexagonal sur la sphère. Couleurs et flore : `Monde._etrangete`. Lois : `docs/ETAPE6.md`.
- `scripts/sim/structures.gd` : îles, arches, géodes au-dessus du sol. Tout ce qui se tient ou se heurte passe par `relief.sous(p)`, `sommet(d)`, `dans(p)`, `bloque(p)`, `perche(p)` ; `hauteur_sol` ne connaît que le sol.
- `scripts/sim/vol.gd` : pilotage, gravité, contact au sol. Aucun affichage, coordonnées de planète.
- `scripts/sim/marche.gd` : astronaute à pied (marche, saut, glissade, obstacles).
- `scripts/sim/survie.gd`, `meteo.gd` : réserves (oxygène, chaleur, santé, carburant) et cycle des tempêtes.
- `scripts/sim/semis.gd` : emplacements du décor, tuile par tuile, depuis la graine.
- `scripts/rendu/planete.gd` : choix, calcul en arrière-plan et affichage des morceaux.
- `scripts/rendu/vaisseau.gd` : maille du vaisseau, train, flammes, phare.
- `scripts/rendu/astronaute.gd`, `decor.gd`, `flore.gd`, `maille.gd` : astronaute animé, décor (MultiMesh), 34 formes de rochers et plantes coloriées par planète, outils de maille.
- `scripts/interface/tableau.gd` : commandes tactiles et instruments, tout en `_draw`.
- `scripts/interface/sonde.gd` : sonde photographe et son album (`user://sonde`) ; la partie en cours est sortie de l'arbre puis remise.
- `scripts/main.gd` : assemblage, caméra, recentrage du monde, finesse automatique.
- `shaders/atmosphere.gdshaderinc` : air commun au ciel, au relief, au décor et aux halos. Les `global` décrivent la planète où l'on est, les `own_*` chaque planète.

## Règles
- Matières : jamais de cas particulier par planète, on ajoute une propriété au tableau. `Monde.matieres` suit l'ordre CREUX à SOMMET, comme `matieres[6]` dans le shader.
- Climat, gel, marée et ombre d'éclipse sont calculés deux fois : `climat.gd` (jeu) et `relief.gdshader` (image). Changer les deux ensemble.
- Hors du fil principal, n'utiliser que `climat.moyenne()`, `climat.vent()` et `hauteur_sol(d, false)`.
- Tout se calcule dans le repère de la planète la plus proche (`ici`), qui tourne avec elle : le sol y est immobile, ce sont le soleil et les autres planètes qui bougent. Le rayon est `relief.rayon`, jamais une constante.
- Le temps des astres est `temps` (main) ; `Systeme` est sans état.
- Affichage recentré sur le vaisseau (`origine`) ; ne jamais supposer que la planète est en (0, 0, 0).
- Raccords : chaque sommet glisse vers la place du morceau parent (CUSTOM0). `PORTEE`, `CELLULES` et les seuils 0.86 / 0.995 du shader vont ensemble ; `verif.gd` mesure les trous.
- `Relief` est lu par plusieurs fils : ne rien y modifier après `_init`.
- MultiMesh : ne jamais changer `instance_count` en jeu (40 à 60 ms de blocage), utiliser `visible_instance_count`.

## Vérifier
- `timeout 180 godot --headless --import --path . < /dev/null`
- `timeout 300 godot --headless --path . -s res://tools/verif.gd < /dev/null` doit finir par `RESULTAT echecs=0`
- Images : `tools/planche.sh sortie.png` ; planètes : `… res://tools/captures.tscn -- univers`, voyage complet : `-- voyage`, 30 planètes : `-- galerie`, phénomènes : `-- genese`, anomalies : `-- anomalies` (`a3` une seule, `r5` en sauter 5), sonde : `-- sonde 28 j3` (univers 28, planète 3)
- Une étape = une branche `claude/etape-N` et une pull request, qui publie un APK d'essai : https://github.com/Ankool29/rogue-space/releases/download/essai/rogue-space.apk
- Chaque push sur `main` vérifie puis publie l'APK : https://github.com/Ankool29/rogue-space/releases/download/latest/rogue-space.apk
