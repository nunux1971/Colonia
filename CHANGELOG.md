# Journal des versions de Colonia

Le numéro de version suit la forme **MAJEUR.MINEUR.CORRECTIF** :
- **CORRECTIF** (0.9.**1**) : on corrige des bugs, sans rien ajouter ;
- **MINEUR** (0.**10**.0) : on ajoute ou on change des fonctions ;
- **MAJEUR** (**1**.0.0) : la première version complète et stable.

Le numéro se règle dans Godot : Projet → Paramètres du projet → Application → Config →
Version (et, pour l'exécutable Windows, dans les préréglages d'export). Il s'affiche sur
l'écran de titre et dans l'aide (H). À chaque version publiée, on ajoute une étiquette git :
`git tag v0.9.0` puis `git push --tags`.

---

## 0.9.0 — 12 décembre 2026 — le jeu est complet, place à la stabilisation

Toutes les règles de l'original sont en place. Il reste à jouer, corriger et équilibrer
avant la 1.0.

### Nouveautés
- **Le nom : COLONIA**, avec son logo (capitales bleu nuit cernées d'or) et son icône.
- **Écran de départ comme l'original** : un menu, puis une question à la fois (difficulté,
  nation avec son hymne, monde, lieu d'arrivée) ; un thème musical propre au titre.
- **La carte vivante** : houle, écume le long des côtes, ombres de nuages, teinte des
  saisons, mouettes, baleines, fumée des villages.
- **Les guerres du roi** et les **mercenaires** ; une **animation de combat**.
- **Des rivaux plus vivants** : ils grandissent avec les siècles (l'Angleterre attire plus
  de colons) ; une nation affaiblie peut se retirer et vendre sa dernière colonie.
- **Bonus de route** : +1 à la production hors nourriture, +2 sur une case labourée ou une
  ressource.
- **Nouvelles des colonies** : une fenêtre de fin de tour (naissances, constructions,
  élèves formés, famines…) avec un bouton pour ouvrir chaque colonie.
- **Plein écran** par défaut, F11 pour basculer (le choix est retenu).
- **Écran de colonie** : clic droit sur une unité (ordres) ou un colon au travail ;
  transbordement direct chariot ↔ navire ; cadre « Autres constructions ».
- **Oublier sa spécialité** (redevenir colon libre), depuis la carte ou la colonie.
- **École** : métiers de base (fermier, pêcheur, bûcheron, mineur, charpentier), sans
  outils ; les autres au collège.
- **Colonizopédie** : page « Règles du jeu », guerriers amérindiens, artillerie.
- **Menu de test (F12)**, seulement dans les versions de débogage.
- **Numéro de version** et ce journal.

### Corrections
- Les unités ne disparaissent plus une case trop tôt en entrant dans une colonie ; les
  navires prennent le large vers l'Europe (et en reviennent) sous nos yeux.
- Glisser une unité sur un village, une colonie rivale ou un ennemi (voisin ou lointain)
  fonctionne ; on peut saisir n'importe laquelle de ses unités pour la faire glisser.
- Une artillerie capturée reste un canon.
- La Marseillaise (une note de trop, trop rapide) et le Wilhelmus corrigés.
- Une fonction déclarée deux fois empêchait le jeu de démarrer.

## 0.1.0-alpha — 11 décembre 2026

Première version publiée : le portage complet depuis la version Python, la nouvelle
carte, l'Europe, les colonies, les Amérindiens, le Congrès, l'indépendance, les convois de
trésor, les guerriers armés et montés, les exigences des chefs, l'intervention étrangère,
la marine royale, les tories, les saisons, l'artillerie endommagée, les sauvegardes
multiples et le menu des ordres.
