# Nouveau Monde

Jeu de stratégie coloniale au tour par tour, hommage aux grands jeux de colonisation des années 90. Le code et les graphismes sont entièrement originaux.

Vous partez d'Europe avec une poignée de colons et un navire. Explorez le Nouveau Monde, fondez des colonies, développez leur économie, commercez avec l'Europe, traitez avec les tribus amérindiennes, affrontez les puissances rivales… puis déclarez votre indépendance.

Le projet existe en deux versions :

- **`version-python/`** : la version complète et jouable, en Python et Pygame (étapes 1 à 7).
- **la racine du dépôt** : la nouvelle version en **Godot 4.7**, en cours de portage, avec des graphismes pixel art dans l'esprit des jeux VGA de l'époque.

## Version Godot (en cours)

Ouvrir le dossier dans Godot 4.7, puis lancer avec **F5**.

Pour l'instant : affichage de la carte avec les nouvelles tuiles, caméra et zoom.

| Commande | Action |
|---|---|
| Molette | Zoom ×1 à ×4 |
| Clic droit ou clic molette maintenu | Faire glisser la carte |
| Flèches | Faire défiler |

### Organisation

```
project.godot           configuration (rendu pixel parfait, scène principale)
scenes/jeu.tscn         scène principale
scripts/
  jeu.gd                charge la carte, la dessine, place la caméra
  donnees_carte.gd      les données du monde (terrains, forêts, reliefs)
  rendu_carte.gd        assemble les tuiles en une image (franges tramées, côtes)
  camera_carte.gd       déplacement et zoom
assets/tuiles/          planches de tuiles 32 × 32 (PNG)
data/carte_test.json    une carte d'essai
outils/
  generer_tuiles.py     régénère les planches de tuiles (numpy, pillow)
  exporter_carte.py     exporte une carte de la version Python vers data/ (pygame)
version-python/         l'ancienne version complète (ignorée par Godot grâce à .gdignore)
```

## Version Python

Il faut Python 3.8 ou plus récent et Pygame 2 (`sudo pacman -S python-pygame` sur Arch / CachyOS).

```bash
python3 version-python/nouveau_monde.py
```

Écran titre : **N** pour une nouvelle partie, **C** pour continuer la partie sauvegardée.

| Touche | Action |
|---|---|
| Flèches / pavé numérique | Déplacer l'unité (le pavé permet les diagonales) |
| Clic gauche | Sélectionner / ouvrir une colonie |
| Clic droit | Aller à la case |
| G | Aller à… (menu de destinations) |
| B | Fonder une colonie |
| P (ou L) | Labourer / défricher |
| R | Construire une route |
| F | Fortifier |
| S | Sentinelle (activer / désactiver) |
| W | Attendre (unité suivante) |
| Espace | Passer le tour de l'unité |
| Tab | Unité suivante |
| C | Centrer la carte sur l'unité |
| V | Partir pour l'Europe (navire en haute mer) |
| E / F2 | Écran Europe |
| T | Routes commerciales |
| I | Rapport sur les tribus |
| D | Diplomatie |
| + / − | Zoom |
| Entrée | Fin du tour |
| F5 / F9 | Sauvegarder / charger |
| F10 | Changer le style graphique |
| F11 | Plein écran |
| Échap | Fermer / quitter |

Réglages facultatifs dans `~/.nouveau_monde.cfg` : `echelle=2` double toute l'interface, `fenetre=1920x1080` fixe la taille de la fenêtre. La sauvegarde est dans `~/.nouveau_monde_sauvegarde.pkl`.
