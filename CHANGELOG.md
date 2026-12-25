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

## 0.29.0 — 25 décembre 2026 — les grands écrans (1440p, 4K)

### L'échelle de l'écran
- Le jeu est dessiné pour 1600 × 1000 points. Sur un grand écran, chaque point devient
  plusieurs pixels : en 4K, Godot agrandissait ×2,16, ce qui donnait des pixels
  inégaux, un dessin et une police moins nets.
- Le réglage « Taille de l'interface » devient « Échelle de l'écran » (menu Options) :
  - **Automatique** (par défaut) : le plus grand multiple ENTIER qui tient dès que
    l'écran le permet. En 4K, c'est ×2 : chaque point fait exactement 2 × 2 pixels, et
    les pixels et la police sont parfaitement nets. On voit aussi un peu plus de carte.
    Sur un écran juste un peu plus grand que le jeu (1440p, 1080p), on remplit l'écran
    comme avant. Sur un écran plus petit (Steam Deck), on réduit pour que tout tienne.
  - **Remplir l'écran** : toute la place, avec un agrandissement exact (×1,44 en
    2560 × 1440, ×2,16 en 4K). C'est un peu moins net.
  - **×1, ×2… pixels nets** : un multiple entier au choix, tant que le jeu y tient. Un
    petit multiple montre plus de carte.
- L'échelle est recalculée quand la fenêtre change de taille.
- L'ancien réglage pouvait agrandir l'interface au point qu'elle ne tienne plus à
  l'écran. Ce n'est plus possible.

### La vue 2.5D sur grand écran
- La vue 3D est maintenant calculée à la vraie résolution de l'écran, jusqu'à ×2 (en 4K :
  3840 × 2160), et non plus à celle du jeu puis agrandie : relief, figurines et ombres
  sont bien plus fins. L'échelle de rendu des options s'applique par-dessus. En qualité
  basse, on reste à la résolution du jeu, pour les petites machines.

## 0.28.2 — 25 décembre 2026 — le tactile du Steam Deck

### Corrections
- L'écran tactile du Steam Deck ne répondait pas du tout. Le journal tiré du Deck a
  montré pourquoi : les touchers arrivent bien, mais chacun avec un numéro de doigt de
  plus (1, 2, 3…), alors que le jeu n'écoutait que le doigt n° 0.
- Le jeu suit maintenant le premier doigt posé, quel que soit son numéro. Un deuxième
  doigt posé en même temps est toujours ignoré. Si le départ d'un doigt a été manqué,
  un nouveau toucher reprend la main au bout de 5 secondes.
- (Le réglage « Écran tactile : géré par le système » ne pouvait pas aider sur le Deck :
  Godot ne convertit lui aussi que le doigt n° 0.)

## 0.28.1 — 25 décembre 2026 — le trésor arrivé en Europe

### Corrections
- Quand un galion débarque un trésor en Europe, une fenêtre le dit clairement : le trésor
  est arrivé sain et sauf, avec sa valeur, l'impôt du roi, ce que l'on gagne et le
  nouveau total du trésor. Avant, une seule ligne parmi les nouvelles du tour le disait,
  et on ne la voyait pas. La fenêtre passe par-dessus l'écran du port, qui s'ouvre en
  même temps.
- Quand le roi emporte le trésor depuis une colonie, une fenêtre fait aussi le compte :
  la part du roi, ce que l'on gagne et le nouveau total.
- Le convoi du trésor vendu en Europe restait dans la liste des unités, déjà détruit.
  Cela pouvait provoquer des erreurs plus tard dans la partie. Il en est maintenant
  retiré.

Nouveau test : outils/test_tresor_europe.tscn.

## 0.28.0 — 25 décembre 2026 — un écran titre vivant, et les options

### L'écran titre
- L'illustration du galion au couchant s'anime, en gros pixels comme elle :
  - des étoiles scintillent et des nuages passent ;
  - des mouettes traversent le ciel ;
  - le soleil palpite et ses reflets étincellent sur la mer ;
  - des vaguelettes passent ;
  - les bords sont légèrement assombris, et le menu se lit mieux.
- Le logo flotte doucement, et un reflet de lumière le traverse de temps en temps.
- Le menu est plus soigné, avec deux groupes séparés par un filet doré :
  - « Nouvelle partie » et ses quatre façons de commencer ;
  - charger, panthéon, Options et quitter.
- Le menu apparaît en fondu.
- En bas, une ligne de chronique change toutes les huit secondes : une date de la
  conquête du Nouveau Monde (1492, Colomb ; 1608, Champlain fonde Québec…).

### Les options
- Nouveau bouton « Options » sur l'écran titre, aussi dans le menu Vue en partie
  (« Options d'affichage… »). Chaque choix s'applique tout de suite et reste gardé.
- Affichage :
  - le mode : fenêtre, plein écran, ou plein écran exclusif ;
  - la résolution de la fenêtre, parmi celles qui tiennent sur l'écran ;
  - la synchronisation verticale ;
  - les images par seconde au plus : 30, 60, 90, 120, 144 ou sans limite (30 ou 60
    économisent la batterie du Steam Deck) ;
  - la taille de l'interface, de 75 % à 150 %.
- Graphismes :
  - les effets d'image ;
  - la vue 2.5D, et sa qualité ;
  - la nouvelle échelle de rendu de la vue 2.5D (100, 75 ou 50 %, pour les petites
    machines) ;
  - le grand texte.
- F11 passe toujours du plein écran à la fenêtre. La fenêtre reprend alors la
  résolution choisie.

Nouveau test : outils/test_options.tscn (il remet les réglages du joueur comme avant).

### Corrections
- L'unité active est toujours au-dessus des autres unités de sa case. Une unité restée
  « devant » d'une ancienne sélection (un navire revenu d'Europe, une unité capturée)
  ne passe plus par-dessus.
- L'unité active ne disparaît plus une fois sur deux en clignotant, ce qui laissait voir
  surtout l'unité du dessous. Elle reste visible, s'éclaire au rythme du clignotement, et
  porte un anneau doré à ses pieds.


### Les sentinelles montent à bord
- Comme dans l'original : dans une de vos colonies, une unité en sentinelle monte d'elle-
  même à bord d'un navire au port qui a de la place. Cela arrive :
  - quand le navire entre au port ;
  - quand on met l'unité en sentinelle (touche S, menu de l'unité, ou dans l'écran de
    la colonie) alors qu'un navire y est déjà ;
  - à chaque fin de tour, si un navire attend au port.
- Un trésor ne monte que sur un galion. Un navire plein n'embarque personne. Une unité
  fortifiée (F) reste à terre : c'est elle qui garde la colonie.

Nouveaux tests : outils/test_unite_active.tscn, outils/test_sentinelles_bord.tscn.

## 0.27.0 — 25 décembre 2026 — de la canne à sucre, des chantiers qui s'arrêtent

### Les ressources des cartes
- La canne à sucre était bien trop rare : 3 ou 4 par carte, souvent loin. Les cultures
  sauvages (canne, tabac, coton) ne poussent que sur une terre dégagée de leur terrain,
  et la plupart de ces terres sont boisées au départ.
- Une terre dégagée qui peut porter une culture en reçoit maintenant une une fois sur
  quatre (au lieu d'une sur dix).
- Une culture peut aussi se cacher SOUS LA FORÊT d'une terre plate de son terrain : de
  la canne dans une savane ou un marécage boisés, du tabac dans un herbage, du coton dans
  une plaine ou une prairie. Elle ne donne rien tant que c'est boisé. Le panneau et
  l'écran de la colonie le disent (« sous la forêt : à défricher »). Une fois la forêt
  défrichée par un pionnier, elle double la production, et un message l'annonce.
- En moyenne, une carte a maintenant une dizaine de cannes à sucre au lieu de 3 ou 4.
  La forêt garde surtout son gibier et ses chênes.
- La canne pousse sur la savane et le marécage, donc plutôt au sud. Cela ne vaut que pour
  les nouvelles parties : une sauvegarde garde ses ressources.

### Les colonies
- Une construction terminée ARRÊTE le chantier : la colonie n'enchaîne plus d'elle-même
  sur un autre bâtiment, ni sur une autre unité. Le message de fin de tour le dit
  (« Port-Royal ne construit plus rien : choisissez la prochaine construction »), et une
  alerte reste sur la carte tant que rien n'est choisi. Dans l'écran de la colonie,
  l'onglet Construction propose « Choisir une construction ». Les marteaux produits
  entre-temps sont gardés en réserve.
- Un atelier qui manque de matière première l'annonce en fin de tour : un charpentier
  sans bois, un forgeron sans minerai, un distillateur sans sucre…
  - « Port-Royal n'a plus de bois : la maison du charpentier est à l'arrêt (plus de
    marteaux). »
  - « Port-Royal manque de bois : la scierie ne fait que 2 marteaux au lieu de 6. »
- Ce message ne vient qu'au tour où la pénurie commence, pas à chaque tour. Pendant la
  pénurie, une alerte reste sur la carte.

Nouveau test : outils/test_chantier_penurie.tscn.

## 0.26.0 — 24 décembre 2026 — l'écran tactile

### L'écran tactile (Steam Deck…)
- Nouveau réglage dans le menu Vue → « Écran tactile : géré par le jeu / par le
  système ».
  - Géré par le jeu (comme avant) : un toucher fait un clic, un glisser fait glisser,
    et un appui long fait un clic droit.
  - Géré par le système : c'est Godot qui change le doigt en souris, sans appui long.
    C'est un recours si le doigt ne répond pas sur une machine.
- Le journal (logs/godot.log) note les 40 premiers touchers et clics de la partie :
  leur sorte, leur position, et si le système annonce un écran tactile. Cela permet de
  voir ce que le Steam Deck envoie vraiment au jeu.

Nouveau test : outils/test_tactile.tscn (un toucher sur l'écran et dans une fenêtre,
l'appui long, le réglage « système »).

### Corrections
- Les filons de minerai n'apparaissent plus que dans les collines et les montagnes, comme
  dans l'original : ni sur les cartes neuves, ni en surprise au défrichage. Un désert, une
  toundra ou un marais donnent toujours un peu de minerai, mais sans filon. Dans une
  sauvegarde, un filon mal placé (en plaine ou en forêt) disparaît au chargement.

## 0.25.0 — 19 décembre 2026 — la ville de trois quarts

### L'écran de la colonie
- Comme dans l'original, les bâtiments de la ville sont vus de TROIS QUARTS : la façade
  de face, et en plus le mur de côté (à droite, à l'ombre, avec ses rondins, briques,
  pierres ou colombages, et une petite fenêtre) et le pan du toit qui s'enfonce vers le
  fond. Cela vaut pour les 30 ateliers, l'hôtel de ville, la chapelle, l'école, la
  douane, l'entrepôt et la presse.
- Les toits à pignon de face montrent leur pignon fait du mur de la maison, avec ses
  planches de rive et un œil-de-bœuf. Les longs toits ont une croupe qui recule vers le
  fond.
- Les accessoires des métiers (roue à aubes, tonneaux, enclume…) restent dessinés de face,
  devant le bâtiment.

## 0.24.0 — 19 décembre 2026 — une ville plus vivante

### L'écran de la colonie
- Comme dans l'original, la verdure entoure les bâtiments : un buisson fleuri à chaque
  coin, des brins d'herbe au pied des murs, et souvent un arbre (feuillu ou sapin) qui
  dépasse derrière le toit.
- Les bâtiments sont éclairés par un soleil venu d'en haut à gauche :
  - une ombre sous l'avancée du toit, et un faîte qui prend la lumière ;
  - le bord droit des murs à l'ombre, ce qui donne du volume ;
  - un reflet de ciel dans les vitres ;
  - une ombre portée sur la cour.
- Le sable de la ville est moucheté de touffes d'herbe, de fleurs et de cailloux. Les rues
  ont des ornières, un milieu bombé, des cailloux et une lisière d'herbe.
- Au bas de la ville, sous la dernière rue, il y a maintenant un potager, un puits et un
  verger.
- L'entrepôt est fait de casiers de planches peintes (en bleu, et en vert pour ce que
  vend la douane), avec un cadre en biseau et des clous, au lieu de cases unies.

## 0.23.0 — 19 décembre 2026 — des cavaliers et des canons plus beaux

### Graphismes
- Les chevaux des dragons et des éclaireurs ont une robe modelée, une crinière et une
  queue en mèches, une bride, des étriers et des balzanes. Le dragon porte un sabre au
  côté, et l'éclaireur une couverture roulée derrière la selle.
- L'artillerie a un fût fretté qui accroche la lumière, une roue cerclée de fer avec son
  moyeu, un écouvillon et un baril de poudre.

## 0.22.0 — 19 décembre 2026 — des navires plus beaux

### Graphismes
- Les navires ont des voiles cousues en laizes, avec une ombre sous la vergue. Leur
  coque montre ses planches. Le château arrière a des fenêtres et une moulure dorées, et
  la proue une figure dorée.
- Le gréement (haubans et étais) apparaît entre les voiles, et des flammes rouges flottent
  aux mâts de misaine et d'artimon. La silhouette ne change pas : le drapeau de la nation
  reste à sa place.
- Chaque navire a sa touche :
  - la caravelle porte la croix rouge sur sa grande voile, le galion une grande croix ;
  - le marchand a des caisses et un tonneau sur le pont ;
  - le corsaire a des voiles rapiécées ;
  - le vaisseau de ligne montre le rouge de ses sabords.
- Sur l'eau, chaque navire a un reflet sombre sous la coque et un sillage derrière lui.
- Le chariot a un cocher sous la bâche, des cordes sur la bâche, et un cheval avec
  crinière, queue, collier rouge et harnais.

## 0.21.0 — 19 décembre 2026 — une carte plus lisible

### Une carte plus claire

- Le chiffre de population est posé sur une petite plaque sombre bordée de la couleur
  de la nation : lisible sur des toits de n'importe quelle couleur.
- Les routes sont plus claires et plus étroites. Une diagonale n'est plus dessinée quand
  les deux côtés de l'angle ont déjà une route : autour des colonies, le réseau ne fait
  plus un grillage de croix. Seul le dessin change, pas les déplacements.
- En vue 2.5D, le fanion d'une unité se colle contre la figurine au lieu de flotter dans
  le coin de la case (les navires le gardent dans le coin).
- La fenêtre de l'objectif se RÉDUIT en un petit onglet « Objectif 3/18 » d'un clic ou
  avec la touche **Tab** (aussi : menu Jeu → « Objectif : réduire / rouvrir »), sur la
  carte comme dans la colonie ou en Europe. Elle reste réduite d'une partie à l'autre, et
  un nouvel objectif fait seulement briller l'onglet.

Nouveau test : outils/test_objectif_onglet.tscn.

## 0.20.0 — 19 décembre 2026 — la vue 2.5D

Un essai, à la manière des jeux « HD-2D » : la carte en relief, en lumière et en
profondeur, sans rien changer aux règles. Tout est derrière des interrupteurs (menu Vue) :
la vue normale reste celle d'avant.

### Nouveautés
- **Effets d'image sur la carte** (menu Vue → « Effets d'image », trois niveaux : complets,
  légers, aucun ; gardé dans les réglages) : un flou de « maquette » en haut et en bas de
  l'écran (la bande du milieu reste nette, comme dans les jeux HD-2D), un halo sur ce qui
  brille, une lumière un peu plus chaude et contrastée, un léger vignettage. L'interface
  n'est pas touchée ; rien n'est calculé sous l'écran d'une colonie ou de l'Europe.
  (scripts/effets_ecran.gd, shaders/effets_ecran.gdshader)
- **La vue 2.5D dans le jeu, étape 1** (menu Vue → « Vue 2.5D oui / non (essai) » ;
  gardé dans les réglages ; éteinte par défaut) : la partie est posée sur un plateau 3D
  en relief (collines et montagnes soulevées), vue par une caméra inclinée, avec le
  soleil, les ombres, le flou de profondeur, un halo et une eau qui ondule. Les arbres,
  collines et montagnes sont DEBOUT et font leur ombre ; ceux des cases inexplorées sont
  cachés. Le jeu est le même : la caméra 3D suit celle du jeu (glisser, molette, suivre
  l'unité, manette), et le clic vise la case sous le pointeur (un rayon jusqu'au
  plateau). Le monde 2D du jeu est redessiné hors écran et sert de texture au plateau.
- **La vue 2.5D, étape 2 : colonies, villages et unités DEBOUT.** Ils passent dans un
  calque à part : le sol est redessiné sans eux, et une seconde image hors écran (fond
  transparent) les dessine seuls. Chaque « figurine » est un rectangle debout qui découpe
  son propre dessin du jeu : fanion et lettre des ordres, clignotement de l'unité active,
  fumées, population, drapeaux, tout y est. Plus d'unité cachée sous une colline. Les noms
  des colonies deviennent des textes 3D toujours lisibles par-dessus les arbres. Un clic
  sur le haut d'une figurine vise SA case (et non le sol derrière elle). Sur les cases
  inexplorées, rien ne dépasse du brouillard.
- **La vue 2.5D, étape 3 (finitions)** : les collines restent peintes à plat sur le sol
  soulevé (debout, elles ressemblaient à des chapeaux de champignon) — seuls les arbres et
  les montagnes sont debout ; relief lissé et soleil plus haut (plus de bandes claires et
  sombres au pied des montagnes) ; ombres adoucies ; noms des colonies un quart plus
  petits ; unités 10 % plus grandes ; figurines et décors tournés entièrement vers la
  caméra (bien verticaux, ils paraissaient tassés vu d'en haut) ; anticrénelage (MSAA et
  contour des dessins lissé, sans flouter le pixel art) ; plus de bande bleu clair au-delà du bord de la
  carte. **Qualité 2.5D** au menu Vue (gardée dans les réglages) : haute (tout), moyenne
  (sans flou de profondeur), basse (sans ombres, flou, halo ni reflets) ; le message donne
  les images par seconde du moment, pour comparer sur le Steam Deck.
- Effets d'image (vue normale) adoucis : la bande nette du milieu passe à 62 % de l'écran
  (complets) et 78 % (légers), le flou des bords est moins fort.
- Vue 2.5D, réglages : la brume ne commence plus que derrière le point visé (elle voilait
  tout l'écran), le halo ne touche plus que ce qui brille, l'image du sol garde ses vraies
  couleurs (elle ressortait délavée), la nappe d'eau ne voile plus les navires.
  (scripts/vue_25d.gd, shaders/vue25d_*.gdshader)
- **Maquette 2.5D** (outils/maquette_25d.tscn, à part du jeu) : la carte de la partie en
  cours posée sur un plateau 3D en relief, caméra inclinée, soleil et ombres, flou de
  profondeur, halo, eau qui ondule ; arbres, collines et montagnes debout. Pour juger de la
  direction avant de toucher au jeu.

Nouveau test : outils/test_vue_25d.tscn.
Les tests tournent aussi SANS ÉCRAN (Godot --headless, par exemple lancés par Claude via
le MCP Godot et outils/godot_sans_ecran.sh) : ceux qui faisaient une capture d'écran la
sautent alors, test_deplacer_manette vérifie sans souris, et test_rythme_rivaux règle
enfin vraiment la difficulté (par Jeu.parametres, comme l'écran de titre).

### Des colonies plus vivantes

- Les maisons ont des volets à la couleur de la nation, quelques fenêtres éclairées, une porte avec linteau et poignée, des rangs de tuiles nets avec un faîte qui prend la lumière, et une ombre sous le toit et au pied des murs.
- Le hameau a maintenant un potager clos, un tas de bûches, un pommier et un habitant.
- Le bourg a un puits sur la place, un potager, des tonneaux et des passants.
- La ville a un moulin à vent, un puits, des tonneaux et une place animée.

## 0.19.0 — 19 décembre 2026 — des terres plus riches

### Changements
- **Plus de ressources précieuses sur les nouvelles cartes** : tabac sauvage, coton
  sauvage, canne à sucre, filons de minerai et d'argent. Une case qui peut porter une
  ressource en reçoit une une fois sur dix (au lieu d'une sur quatorze) ; quand le choix
  existe, les précieuses passent trois fois sur quatre devant les chênes et le gibier ;
  deux ressources ne peuvent plus être côte à côte (avant : pas à moins de 3 cases). Les
  parties en cours gardent leur carte.
- **Une surprise en défrichant** : une fois sur trois environ, la terre dégagée par un
  pionnier révèle une ressource précieuse qui a un sens à cet endroit (tabac sauvage sur un
  herbage, coton sur une prairie ou une plaine, canne sur une savane ou un marécage, filon
  de minerai…). « Surprise : sous les arbres, on découvre du tabac sauvage ! » — avec une
  petite fanfare. Vaut aussi pour les parties en cours.

Nouveau test : outils/test_ressources.tscn.

## 0.18.1 — 19 décembre 2026

### Corrections
- **Des unités jamais jouées** : Entrée (ou Start, ou le bouton « Fin du tour ») finissait
  le tour même quand des unités attendaient encore. Les unités sont proposées dans l'ordre
  de leur arrivée : les colons aux portes d'une colonie, arrivés tard, n'étaient jamais
  atteints (un journal de partie l'a montré : 45 unités en attente à chaque fin de tour,
  dont les 3 colons de Beaupré). Désormais, tant qu'une unité peut encore jouer, le jeu la
  montre et demande « Finir le tour quand même ? » (« Jouer cette unité » / « Finir le
  tour » ; Entrée une seconde fois : finir). Sans unité en attente, le tour finit aussitôt.
  Pour qu'une unité ne soit plus proposée : la fortifier (F) ou la mettre en sentinelle (S).
- **Un maître d'école sans élève le signale** : quand il n'y a plus ni colon libre, ni
  serviteur, ni petit criminel à former dans la colonie, les nouvelles de la colonie le
  disent une fois (« … n'a plus d'élève … Retirez-le de l'école pour qu'il travaille
  ailleurs. »), et l'infobulle de l'école le rappelle. Pareil pour un maître dont le savoir
  demande un collège ou une université. Il reprend dès qu'un élève entre dans la colonie.
- **Le trappeur ne vient plus d'Europe** : comme les planteurs, c'est un savoir du Nouveau
  Monde. Il n'est plus parmi les immigrants ni les recrues des quais (il n'était déjà pas à
  l'académie) ; on l'apprend chez les Amérindiens ou au collège. Une sauvegarde qui en
  proposait un sur les quais le remplace par un autre candidat au chargement.

### Graphismes
- **Des métiers qu'on distingue d'un coup d'œil** (un défaut de l'original) : les maîtres
  artisans portent un tablier de cuir ; les planteurs, un chapeau de paille. Chacun tient
  ce qui le distingue : hautes cannes à sucre, feuilles de tabac pendues au séchoir, panier
  de coton ; le maître tabagiste fume un cigare devant sa boîte de cigares ; le trappeur
  (bonnet de raton laveur) a son piège, le maître fourreur présente un manteau à col d’hermine ;
  le forgeron, un fer rougi ; l'armurier, un mousquet neuf à l'horizontale ; le
  distillateur, une bouteille ; le mineur d'argent, un lingot étincelant ; le serviteur,
  un seau ; le petit criminel, ses fers et son boulet.
  (outils/generer_unites.py → assets/tuiles/personnages.png)
- **Des forêts et des collines plus vivantes sur la carte** : les feuillus ont une ramure
  en touffes (chaque touffe éclairée en haut à gauche, sombre dessous), quelques reflets de
  soleil, un tronc plus épais éclairé d'un côté ; les collines ont de l'herbe, une crête
  qui accroche la lumière et quelques cailloux. Mêmes tailles et mêmes points d'ancrage :
  la carte se compose comme avant. (outils/generer_decors.py → assets/tuiles/decors.png)

Nouveaux tests : outils/test_fin_du_tour.tscn, outils/test_savoirs_europe.tscn,
outils/test_ecole.tscn.

## 0.18.0 — 17 décembre 2026 — des rivaux plus patients, des ordres visibles

### Des rivaux plus patients aux niveaux faciles

En Découvreur, au tour 36, les Anglais avaient déjà 4 colonies, dont une à 5 cases de la
nôtre, et un corsaire pouvait sortir dès les premiers tours : les rivaux avançaient au même
rythme à tous les niveaux. Les niveaux **Initiation**, **Découvreur** et **Explorateur** les
freinent maintenant ; **Conquistador, Gouverneur et Vice-roi ne changent pas**.

| | Initiation | Découvreur | Explorateur | Conquistador et plus |
|---|---|---|---|---|
| Départ des rivaux, de notre point de départ | 18 cases | 16 cases | 10 cases | 6 cases |
| Immigration et croissance de leurs colonies | × 0,4 | × 0,5 | × 0,75 | × 1 |
| Délai entre deux fondations d'une nation | 30 tours | 25 tours | 15 tours | aucun |
| Leurs nouvelles colonies, des nôtres | 8 cases | 7 cases | 5 cases | 3 cases |
| Premier corsaire possible | tour 80 | tour 50 | tour 25 | tour 1 |
| Chance qu'un corsaire sorte | × 0,3 | × 0,5 | × 0,75 | × 1 |

En Découvreur, un colon arrive ainsi tous les 24 tours (16 pour l'Angleterre, au lieu de
12 et 8), et leurs nouvelles colonies restent hors de la zone de 5 cases où elles font
monter la tension. (Si la carte n'a pas de côte assez loin, une nation revient aux 6 cases
habituelles pour son départ.) Les sauvegardes se chargent ; le délai entre deux
fondations compte à partir de la prochaine.

Nouveau test : outils/test_rythme_rivaux.tscn (60 tours en Découvreur, puis en Conquistador).

### Dans la colonie
- **On voit les ordres des unités** : aux portes et dans l'onglet des unités présentes,
  une unité fortifiée, en sentinelle, au travail… porte le même fanion que sur la carte,
  avec sa lettre (F, S, T, R, C) ; l'infobulle et les listes de la manette le disent en
  toutes lettres.
- **Équiper ou déséquiper une unité annule ses ordres** : un pionnier fortifié en attendant
  ses outils n'est plus fortifié quand il les reçoit ; de même pour les mousquets et les
  chevaux, donnés ou rendus (et pour l'équipement acheté sur les quais d'Europe). Le message
  le signale. Un équipement refusé ne change rien.

Nouveau test : outils/test_ordres_colonie.tscn.

## 0.17.1 — 17 décembre 2026

### Corrections
- **On ne pouvait plus déplacer une unité à la manette** sans passer par la roue : depuis
  que A ne fait plus glisser, il ne restait que la croix (une case à la fois) ou
  Y → « Aller à… ». Avec le curseur de case, le **trajet de l'unité active jusqu'à la case
  visée s'affiche**, et **A l'y envoie** (en haute mer, un navire propose de partir pour
  l'Europe). A sur une colonie l'ouvre toujours, A sur une autre de nos unités la choisit,
  A sur l'unité active fait un clic normal. En curseur libre (L3), A reste un simple clic.
- **Une frégate fantôme en mer** : un navire parti pour l'Europe pouvait laisser son image
  sur la carte (immobile, impossible à choisir) si son animation de départ n'allait pas à
  son terme — on croyait avoir deux frégates. L'image est maintenant retirée quoi qu'il
  arrive, 3 secondes après le départ ; l'animation de départ s'arrête avec les autres.

## 0.17.0 — 17 décembre 2026 — l'impôt sans or, des guerres plus rares

Après un premier essai avec une vraie manette, sur PC, et des parties entières jouées
par un joueur automatique (voir Outils). Deux règles changent (d'où le numéro MINEUR).

### Changements
- **L'impôt colonial ne rapporte plus d'or.** Simulé sur des parties entières, il
  rapportait plus que le commerce — jusqu'à 59 000 or avec une seule vente en Europe —,
  qui doit rester le cœur du jeu. Il devient un LEVIER entre prospérité et esprit
  rebelle (touche O, de 0 à 30 %) :
  - léger, il rend les colons heureux (production, croissance) et attire les immigrants,
    comme avant ;
  - lourd, il les mécontente (grèves, départs, moins d'immigrants)… mais « pas de
    taxation sans représentation » : chaque colonie sonne des **cloches** en plus,
    1 par habitant et par tour à 20 %, 2 à 30 %. Elles comptent pour le soutien à
    l'indépendance et pour les pères fondateurs.
  Le budget (trésor, science, fêtes) disparaît avec le revenu ; la fenêtre, le panneau,
  le conseil, l'aide et la Colonizopédie suivent. Les sauvegardes 0.15 et 0.16 se
  chargent (leur budget est ignoré).
- **Des guerres plus rares.** Simulé, chaque rival finissait par déclarer la guerre,
  encore et encore (13 déclarations dans une partie), même au niveau Découvreur : la
  tension montait avec toutes leurs colonies à 8 cases des nôtres — or ils en fondent
  des dizaines. Désormais :
  - seules leurs colonies à **5 cases ou moins** des nôtres font monter la tension ;
  - elle retombe d'elle-même plus vite (0,5 par tour au lieu de 0,3) ;
  - après une paix, elle repart de 10 (au lieu de 25), avec une **trêve de 30 tours** ;
  - les chances de déclarer la guerre et de lancer une expédition dépendent aussi du
    niveau (plus rares en Découvreur, plus fréquentes en Vice-roi).

### Corrections
- **A ne fermait pas les fenêtres** (annonces, questions…) : quand une fenêtre est
  ouverte, Godot lui envoie directement les boutons de la manette, qui n'arrivaient plus
  à manette.gd — il fallait le clavier. Les boutons et les gâchettes sont maintenant lus
  à chaque image, fenêtre ouverte ou non : A appuie sur le bouton visé (et ferme une
  annonce), B annule, la croix change de bouton.
- **« Partir pour l'Europe » ne faisait rien** hors de la haute mer (l'ordre exigeait
  d'y être déjà, et ne le disait que dans le bandeau). Il s'appelle maintenant **« Vers
  l'Europe »** et marche de partout : le navire va d'abord à la haute mer la plus
  proche, puis fait voile vers l'Europe en y arrivant.
- **Pas de débarquement à la manette** : la roue d'un navire chargé, le long de la côte,
  propose **« Débarquer… »** — les passagers descendent sur la case de terre choisie
  (directement s'il n'y en a qu'une).
- **La roue était trop grosse** : plus petite, posée sur une ellipse (les étiquettes ne
  se chevauchent plus, même nombreuses), avec des libellés plus courts (« Aller à… »,
  « Vers une colonie… », « Attendre », « Menus… »).

### Corrections trouvées en simulant des parties entières
Un joueur automatique (voir Outils) a joué des parties complètes, de 1492 à 1850 :
- **Un plantage** pendant la guerre d'indépendance : la question « transporter le trésor ? »
  attend que la carte soit libre ; si le roi capturait le convoi entre-temps, elle le
  retirait avec la fonction de NOS unités — détruit mais resté dans la liste du roi, il
  faisait planter le jeu à l'image suivante. La question vérifie maintenant que le convoi
  et la colonie sont toujours à nous, et retirer une unité la retire des deux listes
  (les nôtres et celles des rivaux), quoi qu'il arrive.
- **Une erreur au débarquement** : si un passager disparaissait (entré dans une colonie,
  colonie fondée) avant que le navire ait fini d'arriver à l'écran, l'animation cherchait
  à le montrer quand même.
- **Une charpenterie à 4, 5 ouvriers ou plus** : un colon qui entrait dans une colonie sans
  case de nourriture libre allait chez le charpentier, même complet (3 places). Il prend
  maintenant la case libre qui rapporte le plus, sinon un atelier qui a de la place.
- **Deux colonies du même nom** : le nom d'une nouvelle colonie dépendait du NOMBRE de
  colonies ; après une colonie perdue, la suivante prenait le nom d'une colonie existante
  (et les rivaux, eux, recommençaient leur liste sans numéroter). Maintenant : le premier
  nom libre de la liste, puis « Québec 2 »…
- **Les rivaux perdaient leur or** (et leurs marchandises en attente d'un navire) à
  chaque chargement d'une partie : ils les gardent.
- **Des fenêtres l'une sur l'autre** (Godot n'en veut qu'une « exclusive » à la fois) :
  le choix d'un père fondateur s'ouvrait par-dessus une exigence en fin de tour, ou en
  refermant la salle du Congrès ; les choix de la Fontaine de Jouvence s'empilaient. Ils
  attendent maintenant que la carte soit libre.

### Outils
- `outils/simulation.gd` et ses scènes `outils/simulation_a.tscn` à `simulation_d.tscn`
  (F6) : un joueur automatique joue une PARTIE ENTIÈRE (débarquer, fonder, placer,
  labourer, explorer, défendre, commercer avec l'Europe, impôt, indépendance), vérifie
  l'état du jeu à chaque tour, enregistre et recharge la partie à la fin, et écrit un
  bilan (score, guerres, colonies perdues et comment, durée des tours…). Vos réglages
  et votre sauvegarde automatique sont protégés (copiés au début, remis à la fin).
  A : France, Conquistador, 1850 · B : Angleterre, Vice-roi, vraie carte, impôt 30 %,
  indépendance en 1760 · C : Hollande, Initiation, impôt 0 %, 1700 · D : Espagne,
  Découvreur, Nouveau Monde inconnu, indépendance en 1700.
- `outils/test_tresor_capture.tscn` (F6) rejoue le plantage du trésor capturé.
- `outils/test_vraie_manette.tscn` (F6) envoie à Godot de VRAIS appuis de manette, comme
  une manette branchée : A ferme une annonce, B annule, la croix change de bouton, une
  liste se parcourt, Y maintenu + stick envoie un navire vers l'Europe, des passagers
  débarquent, un navire part de la côte (18 vérifications). Les autres tests appellent
  les fonctions directement : ils n'auraient pas vu le problème des fenêtres.

---

## 0.16.0 — 17 décembre 2026 — la manette, pour de bon

Après un essai sur le Steam Deck : la manette imitait la souris, et c'était l'enfer. Elle
a maintenant ses propres commandes.

### Nouveautés
- **La roue des ordres** : on **maintient Y**, les ordres de l'unité active s'affichent en
  cercle (fonder ou entrer, aller à, labourer, route, partir pour l'Europe, explorer,
  route commerciale, fortifier, sentinelle, annuler, attendre, passer), puis le port
  d'Europe, l'impôt et le Congrès. On pointe avec le stick gauche, on relâche Y (ou A).
  B, ou relâcher sans rien pointer : rien. Un appui bref sur Y passe toujours l'unité.
  Seuls les ordres possibles pour cette unité apparaissent.
- **« Aller à… » en visant** : depuis la roue, on vise la case avec le curseur — le trajet
  prévu s'affiche — puis A. B annule. (Au clavier et à la souris aussi : Échap annule.)
- **Le curseur saute de case en case** sur la carte : une poussée du stick = une case
  (les diagonales aussi), le stick tenu = des pas répétés, et la carte suit. Il rejoint
  tout seul chaque nouvelle unité active. **L3** bascule vers le curseur libre (pour les
  menus et le panneau), et retour. Dans les écrans (colonie, Europe), le curseur reste libre.
- **R3** centre la carte sur l'unité active.
- **La colonie et le port d'Europe sans glisser-déposer.** Dans ces écrans, Y maintenu
  ouvre leur propre roue, dont les ordres ouvrent des **listes** de gros boutons : la croix
  ou le stick choisissent, A valide, B revient. Elles servent aussi à la souris.
  - **Placer un colon…** : on choisit un habitant (ou une unité aux portes), puis son
    poste, dans une liste triée du plus utile au moins utile, avec ce qu'il y produirait
    vraiment (« Case nord, forêt : +4 bois », « Maison du charpentier : +3 marteaux »,
    « manque de sucre » quand la matière première fait défaut). Sortir aux portes,
    équiper, embarquer sont aussi proposés. La liste revient pour enchaîner.
  - **Charger / décharger…** : chaque choix charge ou décharge une cale d'un navire ou
    d'un chariot (ou fait monter, descendre un passager), puis la liste revient.
  - **Équiper une unité…**, **Placer au mieux**, **Annuler le placement**, **Fermer**.
  - **Changer une production…** (ce que récolte un colon aux champs), **Chantier…**
    (changer de construction, ou l'acheter), **Régler la douane…**.
  - Au port d'Europe : **Vendre la cargaison…** (avec le prix et l'or après l'impôt),
    **Acheter des marchandises…** (une cale, au plus ce qu'on peut payer et charger),
    **Embarquer / débarquer…**, **Choisir le navire…**, **Recruter…**, **Former un
    spécialiste…**, l'arsenal, et **Partir pour le Nouveau Monde**.
- **Toutes les fenêtres et tous les menus se pilotent sans viser** : dans une annonce,
  une question, un achat, la croix (ou le stick) passe d'un bouton à l'autre — le bouton
  visé est teinté de doré —, gauche / droite règlent un curseur (l'impôt, par exemple),
  A appuie, B annule (comme Échap). Dans un menu (clic droit, barre du haut) : la croix
  monte et descend, A choisit, B referme. L'écran de titre et ses étapes (nation,
  difficulté, carte…) se jouent de la même façon.
- **Les menus du haut dans la roue** de la carte (« Menus ») : Jeu, Vue, Ordres, Rapports,
  Commerce, Colonizopédie, en listes. Plus besoin d'aller viser la barre.
- Le **README** est à jour (Godot 4.8, commandes au clavier et à la manette, organisation
  du projet, tests).

### Corrections
- **Sur la carte, A ne fait plus jamais glisser une unité** : le pouce gauche restait sur
  le stick, et le moindre mouvement entre l'appui et le relâchement envoyait l'unité
  ailleurs. A choisit une unité ou ouvre une colonie ; pour aller loin, la roue.
- **Le navire restait coincé en Europe** : Start (Entrée) et B fermaient l'écran sans le
  faire partir, et aucun bouton ne permettait d'y revenir. Au port d'Europe, **Start fait
  maintenant partir le navire choisi** (le bouton « Partir pour le Nouveau Monde » le
  dit) ; sans navire au port, Start ferme l'écran. Et la roue rouvre le port d'Europe.
- L'aide (H) et le conseil de la manette décrivent les nouvelles commandes (le conseil
  revient une fois, même s'il avait déjà été lu).

### Outils
- `outils/test_manette.tscn` (F6) vérifie la roue, la visée et le départ d'Europe
  (23 vérifications), et enregistre une capture de la roue.
- `outils/test_fenetres.tscn` (F6) vérifie A / B / croix dans une question, une annonce,
  la fenêtre du budget et un menu, puis le chantier, les productions, les menus du haut et
  la formation en listes (18 vérifications).
- `outils/test_listes.tscn` (F6) joue une colonie et le port d'Europe par les listes,
  comme à la manette : placer un colon, le passer à la charpenterie, charger et décharger
  un navire, vendre, acheter (21 vérifications).

---

## 0.15.0 — 16 décembre 2026 — l'impôt colonial

Première étape de docs/conception_economie_science.md.

### Nouveautés
- **L'impôt colonial** (touche **O**, ou menu Rapports → « Impôt colonial et budget ») :
  chaque colonie verse au gouverneur *habitants × 2 × taux / 10* pièces d'or par tour.
  Le taux se règle de 0 à 30 % (10 % au départ). À ne pas confondre avec l'impôt du roi,
  prélevé sur les ventes en Europe, qui ne change pas.
- **Le budget**, comme dans Civilization : trois curseurs liés (leur somme fait toujours
  100 %) partagent le revenu entre le **trésor** (de l'or), la **science** (des points,
  gardés pour les découvertes de l'étape 3) et les **fêtes**. La fenêtre montre tout en
  direct : revenu, gain par tour, satisfaction et effets, colonie par colonie.
- **La satisfaction** de chaque colonie, de −3 à +3 : impôt (+2 à 0 %, 0 à 10 %, −1 à
  20 %, −2 à 30 %), fêtes (+1 par tranche de 25 % du budget), liberté (+1 à 50 % de
  rebelles), tories trop nombreux (−1). Chaque point donne **+10 % de production** (sauf
  la nourriture) et **10 % de nourriture en moins** pour qu'un colon naisse ; un point
  négatif, l'inverse.
- **Grève et départs** : une colonie à −3 risque, à chaque tour (une chance sur cinq),
  qu'un bâtiment s'arrête un tour ou qu'un colon reparte en Europe.
- **L'immigration** dépend de l'impôt colonial : il faut 40 % de croix en plus à 30 %,
  20 % de moins à 0 %.
- Le panneau de droite montre l'impôt colonial et ce que le trésor gagnera au prochain
  tour ; l'écran de colonie, la satisfaction, la nourriture nécessaire et une grève en
  cours ; le conseiller des colonies, une colonne « Satisfaction ».
- Un nouveau conseil présente l'impôt colonial, et la Colonizopédie (Règles du jeu)
  l'explique, ainsi que la satisfaction.

### Compatibilité
- Les anciennes sauvegardes se chargent : impôt colonial à 10 %, tout le budget au
  trésor. Les colonies rivales ne sont pas concernées pour l'instant (étape 5).

### Outils
- `outils/test_gouvernement.tscn` (F6) lance une partie, fonde une colonie et vérifie
  les règles une à une (31 vérifications), puis enregistre une capture de la fenêtre
  du budget dans le dossier des journaux du jeu.

---

## 0.14.1 — 16 décembre 2026

### Corrections
- **Fleuves** : deux cases de fleuve voisines étaient toujours reliées, même quand elles
  n'appartenaient pas au même cours — d'où des rectangles et des « échelles » d'eau qui
  n'existaient pas. Chaque case retient maintenant vers quels voisins son fleuve coule
  vraiment, et seuls ces bras sont dessinés. Un fleuve n'a plus qu'une embouchure.
- **Fleuves** : ils ne sont plus tirés à la règle. Le tracé fait de temps en temps un pas
  de côté, et le cours fait un petit coude au milieu de chaque case. (Pour une même
  graine, les fleuves des nouvelles parties ne sont plus ceux de la 0.14.0 ; les
  sauvegardes existantes gardent les leurs.)
- Onze avertissements de Godot au lancement (variables qui en masquaient d'autres,
  paramètre inutilisé, touche simulée par le menu Jeu) : plus aucun.

### Outils
- `outils/apercu_fleuves.tscn` (F6) dessine trois cartes entières en PNG, dans le
  dossier des journaux du jeu, pour vérifier les fleuves sans jouer.

---

## 0.14.0 — 14 décembre 2026 — le Steam Deck et l'original

### Nouveautés
- **Jouer à la manette** (Steam Deck, manette Xbox…) : le stick gauche déplace un
  curseur, A (ou R2) clique — maintenu, il fait glisser —, L2 fait un clic droit ; B ferme,
  X fonde, Y passe l'unité, Start finit le tour, Select ouvre l'aide ; la croix déplace
  l'unité, le stick droit la carte, LB / RB zooment, L3 laboure, R3 trace une route. À la
  manette, les conseils, les objectifs et « Que faire ? » nomment les boutons au lieu
  des touches, et un conseil présente la manette la première fois.
- **Écran tactile** : un toucher = un clic, glisser le doigt = faire glisser, un appui
  long = un clic droit.
- **Petit écran** : le grand texte est activé d'office (on peut toujours le couper).

### Comme dans l'original
- **Les fleuves** : rivières et grands fleuves descendent des collines vers la mer. On y
  circule trois fois plus vite, comme sur une route, et la case produit davantage
  (rivière : +1 nourriture et +1 au reste ; grand fleuve : +2 nourriture et +1). Les
  anciennes parties en reçoivent au chargement.
- **Les forts tirent** : à la fin de chaque tour, un fort ou une forteresse bombarde un
  navire ennemi voisin (nation en guerre, corsaire, flotte du roi) ; chaque artillerie de
  la colonie renforce le tir.
- **Les capitales amérindiennes** : une par tribu (un panache de plumes rouge et or),
  mieux défendue, plus riche, avec plus de terres. Si elle tombe, toute la tribu se
  soumet et paie un tribut.
- **Les filons d'argent s'épuisent** au bout de 60 tours d'exploitation (l'infobulle de
  la case dit ce qu'il reste).
- **L'embuscade** : une unité qui attaque depuis une forêt ou des collines frappe 25 %
  plus fort, depuis une montagne 50 % (pas contre une colonie ni un village).
- **Le conseiller militaire** (menu Rapports) : par colonie, ses défenses, ses soldats,
  son artillerie, et ce qui la menace ; les guerres en cours.
- **Le Panthéon des gouverneurs** (écran de titre, menu Rapports) : les dix meilleures
  parties, inscrites quand le score est figé (retraite ou 1850).
- **Des scènes animées** pour les grands moments : la première colonie, une cité
  oubliée, la Fontaine de Jouvence, la déclaration d'indépendance, la victoire.

### Changements
- Les objectifs guidés s'affichent d'office en Initiation et en Découvreur, plus aux
  niveaux supérieurs (le menu Jeu les montre ou les cache, et retient le choix).

### Corrections
- Europe : deux navires au même point de la traversée étaient dessinés l'un sur
  l'autre ; ils voguent maintenant en escadre, côte à côte.
- Le cadre des objectifs : le texte ne colle plus au bord.
- La fenêtre de fondation ne prétend plus que les colons dressent une palissade.

---

## 0.13.0 — 14 décembre 2026 — un jeu qui s'explique

### Nouveautés
- **Apprendre à jouer** (écran de titre) : une partie d'initiation, sans rien à choisir —
  un petit Nouveau Monde, le niveau Initiation, conseils et objectifs remis à zéro, et un
  navire qui emporte d'emblée un soldat, un pionnier, un fermier et un éclaireur. Ce
  qui ne sert pas encore l'objectif en cours (l'Europe, une deuxième colonie, le
  Congrès, la diplomatie, les routes commerciales) est refusé, avec une explication.
- **Niveau « Initiation »**, plus facile que Découvreur : pas de raids ni de tributs
  amérindiens, une colère qui monte à peine, pas de tories, pas de hausse d'impôt, des
  rivaux paisibles, 2 000 or au départ. (Les anciennes sauvegardes gardent leur niveau.)
- **Objectifs guidés** : un cadre, en haut à gauche de la carte, montre l'objectif en
  cours et comment l'atteindre, étape par étape (où cliquer, quoi faire glisser), avec
  le compte quand il y en a un — 18 objectifs, de la première colonie à la victoire.
  Un nouvel objectif fait briller le cadre ; chacun atteint rapporte de l'or. Le cadre
  est une fenêtre flottante, visible aussi dans les écrans de colonie et d'Europe, qu'on
  déplace en la faisant glisser. Clic : replier ; menu Jeu : « Objectifs oui / non ».
- **Placer au mieux** (bouton de l'écran de colonie) : les colons se répartissent tout
  seuls — experts à leur métier, assez de nourriture, du bois et un charpentier pour le
  chantier, des cloches. Clic droit sur le bouton : revenir à la répartition d'avant.
- **Alertes sur la carte** : de petites pastilles clignotent sous une colonie en cas de
  famine, d'entrepôt plein au prochain tour, de chantier bloqué ou à l'arrêt, d'unités
  qui attendent aux portes ; le détail s'affiche dans le panneau (souris dessus).
- **Bons endroits pour fonder** : avec un colon hors d'une colonie, les trois meilleures
  cases des environs sont entourées d'un anneau (doré pour la meilleure).
- **Où lâcher ?** Pendant un glisser (colon, marchandise, cale), les zones qui
  l'acceptent s'entourent de vert.
- **Grand texte** (menu Jeu) : infobulles, fenêtres, menus, objectifs et panneau en
  plus gros caractères.
- **Premiers pas** (menu Colonizopédie) : le guide du débutant, en 12 étapes, des
  premiers colons à l'indépendance. L'aide (H) et le premier conseil y renvoient.
- **« Que faire ? »** : sous l'unité active, dans le panneau de droite, une ligne dit ce
  qu'elle peut faire là où elle est, et avec quelles touches (elle disparaît si l'on
  coupe les conseils).
- **Plus de conseils** : chariot, soldats, artillerie, trésor, rencontre d'autres
  Européens, famine, premier père fondateur, école, tories, deuxième colonie, faire
  grandir la colonie, raid amérindien, guerre d'indépendance, portes de la colonie,
  premier converti.
- **Bulle des villages amérindiens** (une nouveauté par rapport à l'original) : la
  souris immobile sur le village d'une tribu rencontrée montre ses relations (humeur,
  prix des terres, mission, guerriers armés ou montés), son enseignement, son commerce
  (désirs, ce qu'il vend et à quel prix, son or) et ce qu'on peut y faire.
- **Infobulles qui expliquent** : dans la colonie, la souris immobile sur une unité aux
  portes ou sur un habitant dit où il est le plus utile et tout ce qu'on peut en faire
  (glisser vers un poste, embarquer, clic pour l'équiper, clic droit pour ses ordres,
  touches du pionnier…). Les cases (forêt, ressource, centre de la colonie) et
  l'entrepôt (capacité, naissances, famine) s'expliquent aussi ; un clic sur un colon
  aux champs change ce qu'il produit.

### Corrections
- Un converti venu d'une mission (ou un cadeau d'une tribu amie) apparaissait sans
  prévenir : il est maintenant annoncé dans les nouvelles de la colonie qui l'accueille.

---

## 0.12.0 — 14 décembre 2026 — conseils et port d'Europe

### Nouveautés
- **Aide contextuelle** : votre secrétaire donne un conseil la première fois que quelque
  chose arrive — début de partie, premier débarquement, première colonie, premier passage
  en Europe, premier village, première ruine, premier pionnier, premier éclaireur, Congrès,
  entrepôt plein, registre des unités, cap des 50 % de rebelles. Chaque conseil ne
  s'affiche qu'une fois (« Compris » / « Ne plus afficher les conseils ») ; menu Jeu :
  « Conseils oui / non » et « Revoir tous les conseils ».
- **Le port d'Europe redessiné** en une seule scène : les quais, la taverne, l'arsenal et
  l'académie, la mer où l'on voit les navires faire la traversée, les cales des navires
  accostés.
- **Hymne espagnol** : la Marcha Real, réécrite d'après la partition.
- **Colonizopédie des unités illustrée** : chaque unité avec son dessin, ses chiffres
  (mouvements, cales, attaque / défense, prix en Europe), son utilité et où la placer —
  navires, unités de terre, colons, experts des champs, maîtres artisans — et une
  section sur l'équipement (outils, mousquets, chevaux).
- **La molette fait défiler** les fenêtres trop longues pour l'écran (aide, annonces,
  rapports…) : le texte passe dans une zone à barre de défilement.

### Corrections
- Colonizopédie : les tableaux (ressources, constructions, pères fondateurs…) étaient
  coupés à droite ; la fenêtre prend maintenant la taille de son contenu.
- Règles du jeu : les titres des paragraphes, jaune pâle sur le parchemin, sont
  maintenant lisibles.

### Règles
- **La première colonie doit être au bord de la mer**, pour que les navires puissent y
  accoster.

### Technique
- Passage à **Godot 4.8**.

---

## 0.11.0 — 13 décembre 2026 — une ville vivante

### Nouveautés
- **La ville de la colonie redessinée, comme dans l'original** : les bâtiments posés
  librement sur le sable, sans nom écrit (il apparaît au survol) ; un **bosquet** pousse
  là où rien n'est encore construit ; les ouvriers se tiennent devant leur bâtiment, sur
  la rue. La presse, l'entrepôt, l'**enclos à chevaux** (avec leur nombre), la douane et
  les **docks** (quai, cale sèche, chantier naval) ont leur dessin ; une haie, une
  palissade, un fort ou une forteresse ferme le bas de la ville.
- **Chaque métier a sa silhouette**, à ses trois niveaux : scierie à roue à aubes, forge
  au feu rougeoyant puis fonderie, arsenal crénelé avec son canon, distillerie à cuve de
  cuivre, séchoir à tabac de chaume, filature à étages, comptoir à véranda…
- **Ça bouge** : la fumée monte des cheminées, les roues à aubes tournent ; une pastille
  pâle montre ce que produit un bâtiment vide.
- **Registre des unités** (touche U, menu Rapports) — une nouveauté : toutes vos unités,
  leur lieu et leur état, un filtre par sorte d'unité (les chariots à part des navires,
  les bûcherons à part…) et un filtre « unités qui ne font rien » ; « Voir » mène à
  l'unité, à sa colonie ou à l'Europe.
- **Douane** : dans l'entrepôt, les marchandises qu'elle vend sont en vert ; on règle la
  douane d'un clic sur son bâtiment.
- **Entrepôt plein** : en déchargeant, une fenêtre propose de ne décharger que ce qui
  tient, de tout décharger (en annonçant la perte), ou — avec une douane — de faire
  vendre le surplus.
- **Colonies sur la carte** : la couleur du chiffre de population dit la liberté (vert
  à 50 %, or à 100 %, rouge si les tories freinent) ; la forteresse se distingue du fort
  (pierre grise, donjon, bastions, canons, fossé). Le bonus de liberté est affiché.
- **Messages** : le bandeau du bas est remplacé par un bloc dans le panneau de droite ;
  un clic ouvre tous les messages du tour.
- **Nouvelles des colonies** : « Voir… » retire les lignes de la colonie visitée.
- **Congrès** : écran des activités sur parchemin, gravure encadrée, portraits des pères.

### Changements de règles
- **Usines** (niveau 3) : leurs ouvriers peuvent produire 50 % de plus, mais une unité
  de matière ne donne jamais plus d'une unité de produit (écart voulu avec l'original).
- **Peter Minuit** : les terres indiennes sont cédées — plus de question, et toutes les
  cases autour des colonies sont utilisables.

### Corrections
- Un filon d'argent (ou de minerai) sur une montagne ne doublait pas la production.
- Un village sans or proposait de « vendre pour 0 or ».
- Erreurs au lancement de la partie (son du clic pendant le changement de scène).

---

## 0.10.10 — 12 décembre 2026

Regroupe les versions 0.10.9 et 0.10.10.

### Nouveautés
- **Le port de la colonie, comme dans l'original** : les navires et chariots alignés sur
  le quai (un clic choisit celui qu'on charge), et dessous la rangée de ses cales —
  noires avec une flèche quand elles sont libres, des caisses pour les places que le
  véhicule n'a pas.
- **La douane se règle** : un clic sur « [Douane] » (Autres constructions) ouvre sa
  fenêtre — les marchandises qu'elle vend, et la quantité à garder dans l'entrepôt.
  Réglages propres à chaque colonie, enregistrés dans les sauvegardes.

### Corrections
- Un banc de poissons double maintenant la pêche (il ne servait à rien).
- La fenêtre « Nouvelles des colonies » reste ouverte : « Voir… » la cache le temps de
  la visite, elle revient en sortant de la colonie ; seul « Continuer » la ferme.

---

## 0.10.8 — 12 décembre 2026

Regroupe les versions 0.10.1 à 0.10.8 : des retours de test, surtout des corrections et
des conforts de jeu. Le dépôt GitHub s'appelle désormais **colonia**.

### Nouveautés
- **Exploration automatique** des éclaireurs (clic droit → « Explorer automatiquement ») :
  ils vont vers la terre inconnue la plus proche et fouillent les ruines connues.
- **Fontaine de Jouvence** : on choisit soi-même les immigrants parmi les candidats
  d'Europe, de 8 (Découvreur) à 4 (Vice-roi).
- **Combats** : une fenêtre « Victoire ! » ou « Défaite… » annonce l'issue.
- **Navires** : les passagers débarquent d'eux-mêmes en entrant dans une colonie ; un
  navire glissé en haute mer demande s'il doit y rester ou filer vers l'Europe ; en
  Europe, glisser un navire vers « Vers le Nouveau Monde » le fait partir.
- **Défrichage** : le bois va à la colonie la plus proche (2 cases), selon la forêt.
- **Se retirer** termine vraiment la partie (détail du score, retour au titre ou quitter).
- **Niveau Découvreur** : pas de guerres du roi ; plus de spécialistes parmi les
  immigrants (aussi au niveau Explorateur) ; l'éclaireur offert attend sur les quais.
- **Nouvelles des colonies** : de nouveau en fin de tour sur la carte (sans doublon dans
  la colonie).

### Corrections
- Les fenêtres (annonces, nouvelles, visite d'un village, trésor…) ne s'ouvrent plus
  par-dessus un autre écran : elles attendent le retour sur la carte, une à la fois.
- L'animation et le jeu restent d'accord : un passager n'apparaît plus avant son navire,
  les ruines ne disparaissent plus avant l'arrivée de l'éclaireur, les fenêtres attendent
  la fin des déplacements.
- Les rivaux ne fondent plus une deuxième colonie avant que la première ait 3 habitants,
  et toujours près de leurs colonies existantes.
- Plus de docks (ni cale sèche, ni chantier naval) dans une colonie loin de l'eau.

---

## 0.10.0 — 12 décembre 2026 — le jeu s'embellit

Des ajouts visibles (donc un numéro MINEUR), sans changer les règles, sauf l'éclaireur
offert au niveau Découvreur.

### Nouveautés
- **Les unités s'animent** : une marche à deux images à terre, le pavillon de la nation
  qui flotte sur chaque navire (noir pour le corsaire) et sur chaque colonie, une ombre
  douce sous les unités.
- **L'interface habillée** : des fondus entre la carte et les écrans, une police à
  empattements en pixels pour les titres (assortie au logo), un cadre doré aux coins
  sertis de rubis autour des fenêtres, du Congrès et du menu de départ.
- **La ville de la colonie** : des rues de terre sous chaque rangée de bâtiments, des
  arbres, et des passants qui vont et viennent (plus nombreux si la colonie grandit).
- **Les bâtiments** changent à chaque niveau : volets et billot (cabane), enseigne
  pendue et jardinières (atelier), plaque peinte et lucarne à poulie (manufacture),
  avec l'emblème de chaque métier.
- **Le Congrès** : une gravure en hachures de la Cloche de la Liberté ; une salle neuve
  (plafond à caissons, deux lustres, fenêtres cintrées à rideaux rouges, porte à
  fronton, balustrades, dallage en damier).
- **Les nouvelles d'une colonie** s'affichent quand on y entre (la fenêtre de fin de
  tour reste disponible : Jeu → Nouvelles des colonies).
- **Niveau Découvreur** : un éclaireur expert attend sur les quais d'Europe au départ.

### Corrections
- Le nom d'une colonie rivale ne se voyait plus à travers le brouillard.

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
