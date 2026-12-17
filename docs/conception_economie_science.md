# COLONIA : conception de l'économie et de la science

*Document de travail. Les chiffres sont des points de départ à équilibrer en jouant.*

**Avancement** : étape 1 programmée dans la **0.15.0** (`scripts/gouvernement.gd`,
`scripts/fenetre_budget.gd`, touche O). Précisions par rapport au texte ci-dessous :
- impôt par paliers de 5 % : satisfaction +2 / +1 / 0 / 0 / −1 / −1 / −2 de 0 à 30 % ;
- les **tories** trop nombreux donnent −1 (sinon −3, et donc la grève, était impossible) ;
- le bonus de production ne touche pas la nourriture (elle a déjà son effet sur la croissance) ;
- à −3 : une chance sur cinq par tour, moitié grève, moitié départ d'un colon ;
- les points de science s'accumulent déjà, en attendant l'étape 3 ;
- les rivaux ne sont pas concernés (étape 5).
- **0.17.0 : l'impôt ne rapporte plus d'or.** Simulé sur des parties entières, il
  rapportait plus que le commerce (jusqu'à 59 000 or avec une seule vente en Europe).
  Il reste un levier : léger, colons heureux et immigrants ; lourd, mécontentement mais
  des CLOCHES (1 par habitant et par tour à 20 %, 2 à 30 %). Le budget (trésor, science,
  fêtes) a disparu avec le revenu : les étapes 2 (bâtiments économiques, pots-de-vin) et
  3 (science), qui en dépendaient, sont à repenser avant d'être programmées.

---

## 1. Le principe : un budget à partager, comme dans Civilization

Chaque colonie verse un **revenu** au gouverneur, le joueur. Ce revenu dépend de
l'**impôt colonial** choisi. Le joueur le **répartit** entre trois usages, avec trois
curseurs dont la somme fait toujours 100 % :

| Usage | Effet |
|---|---|
| **Trésor** | de l'or, pour acheter, soudoyer, recruter |
| **Science** | des points de recherche, pour découvrir de nouvelles techniques |
| **Fêtes** | de la satisfaction, pour des colons plus heureux et plus productifs |

Plus on donne à l'un, moins les autres reçoivent : c'est tout l'arbitrage.

L'**impôt colonial** fixe la taille du gâteau, le curseur fixe les parts :

- **Impôt faible** (0 à 5 %) : petit revenu, mais immigration facile, colons contents,
  production en hausse.
- **Impôt fort** (20 à 30 %) : gros revenu, mais immigration plus lente, colons mécontents,
  sentiment rebelle en hausse (« pas de taxation sans représentation »).

L'impôt **du roi**, sur les ventes en Europe, ne change pas : il reste à part.

---

## 2. Les règles (chiffres de départ)

**Revenu d'une colonie, par tour :**
`revenu = population × 2 × (1 + bonus des bâtiments économiques) × impôt colonial / 10`

Exemple : une colonie de 6 colons à 10 % d'impôt rapporte 12 par tour.

**Satisfaction de la colonie**, de -3 à +3 :
- impôt : 0 % → +2, 10 % → 0, 20 % → -1, 30 % → -2 ;
- fêtes : +1 par tranche de 25 % du budget ;
- liberté : +1 au-delà de 50 % de rebelles (s'ajoute au bonus actuel).

**Effets de la satisfaction :**
- production : +10 % par point, -10 % par point négatif ;
- croissance : la nourriture nécessaire pour un nouveau colon baisse ou monte de 10 % par point ;
- à -3 : risque de **grève** (un bâtiment s'arrête un tour) ou de départ d'un colon.

**Immigration** : le nombre de croix nécessaires est multiplié par
`1 + (impôt colonial - 10 %) × 2`. À 30 %, il faut 40 % de croix en plus ; à 0 %, 20 % de moins.

---

## 3. À quoi sert l'or

Tout cela existe déjà dans le jeu ou s'y ajoute facilement :

- **Commerce avec l'Europe** : acheter marchandises, colons, navires (existe).
- **Mercenaires** pendant les guerres du roi (existe).
- **Commerce avec les Amérindiens** : acheter leurs marchandises (fourrures, coton…),
  leur vendre outils et mousquets (en partie existant).
- **Soudoyer les Amérindiens** *(nouveau)* : faire baisser la tension d'un village, acheter la
  paix après une attaque, obtenir un éclaireur ou un guide. Le prix monte avec la colère.
- **Soudoyer les Européens** *(nouveau, via la diplomatie)* : acheter la paix, ou payer une
  nation pour qu'elle en attaque une autre.

---

## 4. Les nouveaux bâtiments

Deux chaînes, comme les niveaux des ateliers :

| Bâtiment | Prérequis | Coût (marteaux / outils) | Effet |
|---|---|---|---|
| **Marché** | 4 colons | 64 / 0 | +50 % de revenu ; +1 satisfaction |
| **Banque** | Marché, technique « Banque », 8 colons | 160 / 50 | +50 % de revenu (cumulé) ; 2 % d'intérêts sur le trésor par tour (plafonnés) |
| **Bourse** | Banque, technique « Crédit », 12 colons | 240 / 100 | +50 % de revenu ; les prix d'achat en Europe baissent de 5 % |
| **Bibliothèque** | École | 80 / 0 | +50 % de science |
| **Académie** | Bibliothèque, technique « Lumières » | 200 / 50 | +50 % de science ; forme un spécialiste de plus |
| **Observatoire** | Académie | 240 / 100 | +50 % de science ; +1 de vue pour les navires construits ici |

Les bâtiments de science produisent des points **en plus** de la part du budget : une colonie
« savante » sans impôt reste utile.

---

## 5. La science : un arbre court, trois époques

Une quinzaine de techniques, pas plus : on reste dans un jeu de colonisation. Chacune débloque
**quelque chose de visible** (une unité, un bâtiment ou un bonus net).

| Époque | Techniques (exemples) | Ce qu'elles débloquent |
|---|---|---|
| **Découverte** (1492-1600) | Cartographie, Agriculture tropicale, Métallurgie | +1 de vue en mer ; +1 de sucre, tabac et coton ; outils moins chers |
| **Colonisation** (1600-1700) | Banque, Imprimerie, Fortification, Navigation hauturière | Banque ; bonus aux cloches ; fort amélioré ; traversée plus courte |
| **Lumières** (1700-1800) | Crédit, Lumières, Artillerie de campagne, Médecine | Bourse ; Académie ; nouvelle unité d'artillerie légère ; famines moins graves |

**Nouvelles unités possibles** (à choisir, sans trop en ajouter) :
- **Tirailleur** : soldat léger, bon en forêt (après « Tactiques coloniales ») ;
- **Artillerie légère** : plus mobile que le canon ;
- **Brick** : navire rapide entre la caravelle et la frégate.

**Coût d'une technique** : `100 × numéro d'ordre`, en points de science. Une colonie moyenne à
30 % de science donne environ 5 points par tour : la première technique arrive vers le 20e tour.

**Écran** : une page « Science » dans les Rapports, avec la technique en cours, sa barre de
progression et le choix de la suivante.

---

## 6. Ce qu'il faut surveiller (équilibrage)

- L'or des impôts ne doit **pas écraser le commerce**, qui reste le cœur du jeu. Le revenu
  colonial doit rester inférieur à ce que rapporte un bon navire marchand.
- La science ne doit pas rendre l'indépendance trop facile : les techniques militaires
  arrivent tard, et le roi pourrait aussi « progresser » (armée royale renforcée).
- Les **rivaux** utilisent les mêmes règles, avec un budget simple selon leur caractère :
  l'Angleterre mise sur l'immigration, l'Espagne sur l'or, la Hollande sur le commerce, la
  France sur les Amérindiens.

---

## 7. Charge de travail estimée

| Étape | Contenu | Estimation |
|---|---|---|
| 1 | Impôt colonial, satisfaction, effets sur production et immigration, curseurs (écran) | 2 à 3 séances |
| 2 | Bâtiments économiques (Marché, Banque, Bourse) et usages de l'or (pots-de-vin) | 2 séances |
| 3 | Science : points, arbre, écran, sauvegarde | 3 séances |
| 4 | Contenus débloqués (bâtiments, unités, dessins, Colonizopédie) | 3 à 4 séances |
| 5 | Rivaux, équilibrage, tests | 2 séances et plus |

En tout, **12 à 15 séances** de la taille de celles d'aujourd'hui. Chaque étape est
jouable seule : on peut s'arrêter après l'étape 2 avec un jeu cohérent.

**Proposition** : livrer l'étape 1 dans une version 0.11, la tester, puis décider de la suite.
