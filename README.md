# Nouveau Monde

Jeu de stratégie coloniale au tour par tour, en Python et Pygame. C'est un hommage aux grands jeux de colonisation des années 90 : le code et les graphismes (pixel art généré par le programme) sont entièrement originaux.

Vous partez d'Europe avec une poignée de colons et un navire. Explorez le Nouveau Monde, fondez des colonies, développez leur économie, commercez avec l'Europe, traitez avec les tribus amérindiennes, affrontez les puissances rivales… puis déclarez votre indépendance.

## Contenu

- **Exploration et colonies** : débarquement, rumeurs, fondation de colonies, pionniers (défrichage, labour, routes).
- **Économie** : habitants et métiers, bâtiments, production, entrepôt, croissance, constructions.
- **Commerce avec l'Europe** : traversées, marché aux prix fluctuants, impôts, immigration, recrutement, colons experts, chantier naval.
- **Amérindiens** : tribus et villages, éclaireurs, missions, apprentissage, commerce, cadeaux, humeur et raids. Chevaux et chariots.
- **Puissances rivales** : Angleterre, Espagne, Hollande (et France si vous jouez une autre nation), avec leur IA et la diplomatie. Combats terrestres : soldats, dragons, artillerie, vétérans, captures.
- **Combats navals** : corsaires, frégates.
- **Guerre d'indépendance** : soutien populaire (cloches), armée royale, déclaration, armée continentale.
- **Pères fondateurs**, école, routes commerciales automatiques.
- Cinq niveaux de difficulté : Découvreur, Explorateur, Conquistador, Gouverneur, Vice-roi.
- Carte des Amériques (avec choix du point de départ) ou carte aléatoire.

## Installation

Il faut Python 3.8 ou plus récent et Pygame 2.

```bash
# Arch / CachyOS / Manjaro
sudo pacman -S python-pygame
# Debian / Ubuntu / Mint
sudo apt install python3-pygame
# Fedora
sudo dnf install python3-pygame
# ou, partout
pip install --user pygame
```

## Lancer le jeu

```bash
python3 nouveau_monde.py
```

Écran titre : **N** pour une nouvelle partie, **C** pour continuer la partie sauvegardée.

## Commandes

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

La sauvegarde est enregistrée dans `~/.nouveau_monde_sauvegarde.pkl`.
