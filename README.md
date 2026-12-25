# Colonia

Jeu de stratégie coloniale au tour par tour, hommage aux grands jeux de colonisation des
années 90. Le code et les graphismes sont entièrement originaux, en pixel art dans
l'esprit des jeux VGA de l'époque.

Vous partez d'Europe avec une poignée de colons et un navire. Explorez le Nouveau Monde,
fondez des colonies, développez leur économie, commercez avec l'Europe, traitez avec les
tribus amérindiennes, affrontez les puissances rivales… puis déclarez votre indépendance.

Le jeu est écrit en **Godot 4.8** (GDScript, commenté en français) et se joue au clavier
et à la souris, à la **manette** (Steam Deck, manette Xbox…) ou à l'écran tactile.
L'historique des versions est dans [CHANGELOG.md](CHANGELOG.md).

## Jouer

Ouvrir le dossier dans Godot 4.8, puis lancer avec **F5**. Les préréglages d'export
(Linux, Windows) sont dans `export_presets.cfg`.

Débutant ? Sur l'écran de titre, **Apprendre à jouer** lance une partie d'initiation :
une petite carte, le niveau le plus facile, des conseils et des objectifs guidés. Dans le
jeu, le menu Colonizopédie → « Premiers pas » explique tout pas à pas, et **H** affiche
l'aide complète.

### Clavier et souris

| Commande | Action |
|---|---|
| Flèches / pavé numérique | Déplacer l'unité active (le pavé permet les diagonales) |
| Clic | Choisir une unité, ouvrir une colonie |
| Glisser l'unité active | Aller à une case (aussi : **G**, aller à…) |
| Clic droit | Ordres des unités de la case ; maintenu : faire glisser la carte |
| Molette, **Z** / **X** | Zoom |
| **B** | Fonder une colonie (ou y entrer) |
| **P** / **R** | Labourer ou défricher / tracer une route (pionnier) |
| **F** / **S** / **W** | Fortifier / sentinelle / attendre |
| **Espace** / **Entrée** | Passer l'unité / fin du tour |
| **V** / **E** | Faire voile vers l'Europe / écran de l'Europe |
| **T** | Route commerciale (chariot ou navire) |
| **D** / **I** / **K** | Diplomatie / affaires indiennes / Congrès |
| **O** | Impôt colonial (léger : colons heureux ; lourd : des cloches pour l'indépendance) |
| **J** / **U** | Bilan (score) / registre des unités |
| **C** | Centrer sur l'unité active |
| **F5** / **F9** | Sauvegarder / charger (8 emplacements, plus une sauvegarde automatique) |
| **F2** / **F11** / **H** | Écran de titre / plein écran / aide |

Dans la colonie et au port d'Europe, on glisse colons et marchandises d'un endroit à
l'autre (avec **Maj** : choisir la quantité).

### Manette (Steam Deck…)

| Bouton | Action |
|---|---|
| **Y maintenu** | La **roue des ordres** : pointer au stick gauche, relâcher Y. Sur la carte : les ordres de l'unité (fonder, aller à, labourer, route, débarquer, vers l'Europe…), le port d'Europe, l'impôt, les menus. Dans une colonie ou au port d'Europe : placer un colon, charger, chantier, vendre, acheter… |
| **Y bref** | Passer l'unité |
| Stick gauche | Le curseur, case par case sur la carte (**L3** : curseur libre, et retour) |
| **A** | Envoyer l'unité sur la case visée (son trajet s'affiche) ; sur une colonie : l'ouvrir ; sur une autre unité : la choisir ; dans une fenêtre : le bouton visé |
| **B** | Annuler, fermer, revenir |
| **X** | Fonder une colonie |
| **Start** | Fin du tour ; au port d'Europe : faire partir le navire |
| Croix | Déplacer l'unité ; dans une fenêtre, une liste ou un menu : passer d'un choix à l'autre |
| Stick droit, **LB** / **RB** | Déplacer la carte, zoom |
| **L2** / **R3** / **Select** | Clic droit / centrer sur l'unité / aide |

À la manette, rien ne se fait par glisser-déposer : la colonie et le port se jouent par
**listes** (la croix choisit, A valide, B revient), et les postes d'un colon y sont triés
du plus utile au moins utile, avec ce qu'il produirait.

Écran tactile : toucher = clic, glisser le doigt = faire glisser, appui long = clic droit.

## Organisation

```
project.godot            configuration (rendu pixel parfait, scène principale, autoload Manette)
scenes/titre.tscn        écran de titre (scène principale)
scenes/jeu.tscn          la partie
scripts/
  jeu.gd                 la partie : tours, unités, entrées, annonces
  regles.gd              les règles et les chiffres (terrains, bâtiments, nations…)
  colonie.gd             une colonie : production, croissance, constructions
  gouvernement.gd        l'impôt colonial et la satisfaction des colonies
  europe.gd              le marché, l'impôt du roi, l'immigration
  amerindiens.gd         les tribus ; rivaux.gd : les autres nations européennes
  independance.gd        la déclaration et la guerre ; congres.gd : les pères fondateurs
  generateur_carte.gd    la carte (fleuves, ressources) ; rendu_carte.gd : son dessin
  ecran_colonie.gd       l'écran de colonie ; ecran_europe.gd : le port d'Europe
  manette.gd             la manette et l'écran tactile (autoload)
  roue_ordres.gd         la roue des ordres ; fenetre_liste.gd : les listes de choix
  conseils.gd, objectifs.gd, rapports.gd, sauvegarde.gd…
shaders/                 le brouillard, la carte animée
assets/                  tuiles, interface, police, sons, musique (fabriqués par outils/)
data/carte_test.json     une carte d'essai
docs/                    documents de conception (économie et science)
outils/                  générateurs Python des graphismes et des sons, et les tests :
  test_gouvernement.tscn   l'impôt colonial            (F6 dans Godot sur la scène)
  test_manette.tscn        la roue, la visée, l'Europe
  test_listes.tscn         la colonie et le port par listes
  test_fenetres.tscn       fenêtres et menus à la manette
  test_vraie_manette.tscn  de vrais appuis de manette, du bouton à l'action
  test_deplacer_manette.tscn déplacer une unité à la manette (croix, curseur + A)
  test_depart_europe.tscn  un navire parti pour l'Europe ne laisse pas d'image sur la carte
  test_rythme_rivaux.tscn  60 tours des rivaux en Découvreur puis en Conquistador
  test_ordres_colonie.tscn les ordres dans la colonie (fanions, équipement)
  test_fin_du_tour.tscn    pas de fin du tour sans confirmation s'il reste des unités à jouer
  test_savoirs_europe.tscn pas de trappeur ni de planteur venu d'Europe
  test_ecole.tscn          un maître d'école sans élève le signale (une fois)
  test_ressources.tscn     plus de ressources précieuses, et des surprises en défrichant
  maquette_25d.tscn        essai : la carte en 2.5D (plateau 3D, sprites debout, lumière)
  test_vue_25d.tscn        la vue 2.5D du jeu : allumer, éteindre, viser la bonne case
  test_objectif_onglet.tscn  réduire / rouvrir l'objectif (Tab), le fanion en vue 2.5D
  test_tactile.tscn        l'écran tactile : toucher, appui long, réglage « système »
  test_chantier_penurie.tscn  le chantier qui s'arrête, les pénuries annoncées une fois
  test_options.tscn        l'écran titre animé, la fenêtre des options
  test_unite_active.tscn   l'unité active toujours au-dessus des autres de sa case
  test_sentinelles_bord.tscn  les sentinelles d'une colonie montent à bord des navires au port
  test_tresor_europe.tscn  le trésor vendu en Europe : l'or, la fenêtre, le convoi retiré
  test_tresor_capture.tscn un convoi de trésor capturé pendant une question
  apercu_fleuves.tscn      trois cartes entières en PNG
  simulation_a…d.tscn      un joueur automatique joue une partie entière (1492-1850) et
                           vérifie tout à chaque tour, puis écrit un bilan
version-python/          l'ancienne version complète en Python et Pygame (ignorée par Godot)
```

Chaque test lance une vraie partie, vérifie ses points un à un (« OK » ou « ÉCHEC » dans
la sortie), enregistre une capture dans le dossier des journaux du jeu
(`~/.local/share/godot/app_userdata/Colonia/logs/`), puis se ferme.

Après un `git pull` qui ajoute des scripts, ouvrir une fois le projet dans l'éditeur :
Godot met à jour sa liste des classes (sinon : « Identifier … not declared »).

## Version Python

La première version du jeu, complète et jouable, en Python et Pygame (Python 3.8 ou plus
récent, `sudo pacman -S python-pygame` sur Arch / CachyOS) :

```bash
python3 version-python/nouveau_monde.py
```
