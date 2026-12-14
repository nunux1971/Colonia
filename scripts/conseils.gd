## L'AIDE CONTEXTUELLE : les conseils de votre secrétaire. Chaque conseil s'affiche UNE
## seule fois, la première fois que la situation se présente (le premier tour, la première
## colonie, le premier village…). On peut les couper (« Ne plus afficher les conseils »)
## et les rétablir dans le menu Jeu.
##
## Ce qui a déjà été vu est gardé dans les réglages (user://reglages.cfg) : un conseil lu
## ne revient pas dans une nouvelle partie. « Jeu → Revoir les conseils » remet tout à zéro.
class_name Conseils
extends RefCounted

## [titre, texte] de chaque conseil.
const TEXTES := {
	"debut": ["Bienvenue dans le Nouveau Monde",
		"Votre navire approche des côtes. Déplacez-le avec les flèches (ou le pavé numérique), ou faites-le glisser à la souris vers sa destination.\n\nQuand toutes vos unités ont joué, appuyez sur Entrée pour finir le tour.\nTouche H : l'aide complète.  Touche C : centrer la vue."],
	"terre": ["Débarquer et fonder",
		"Vos colons sont à terre. Cherchez une bonne case : au bord de la mer (obligatoire pour la première colonie), avec de la nourriture autour — prairies, plaines, poisson.\n\nAppuyez sur B pour fonder une colonie. Évitez de vous coller aux villages amérindiens."],
	"colonie": ["Votre colonie",
		"Glissez les colons sur les cases autour de la ville pour récolter (nourriture, bois, coton…), ou dans les bâtiments pour transformer (bois → marteaux, minerai → outils…).\n\nSurveillez la nourriture : en excédent, la colonie grandit ; en déficit, c'est la famine. La bande du bas est l'entrepôt ; à droite, le chantier en cours."],
	"europe": ["Le port d'Europe",
		"Glissez les marchandises des cales vers le marché (en bas) pour les vendre, et du marché vers un navire pour acheter.\n\nLa taverne recrute des colons, l'arsenal vend navires et canons, l'académie forme des experts. Glissez un navire sur la mer, à gauche, pour repartir."],
	"village": ["Les Amérindiens",
		"Un éclaireur peut parler au chef (cadeaux, renseignements) ; un colon peut apprendre un métier ; un missionnaire peut fonder une mission.\n\nRespectez leurs terres : achetez-les plutôt que de les prendre, sinon la colère monte et ils finiront par attaquer."],
	"ruine": ["Rumeurs et ruines",
		"Les ruines et les rumeurs cachent des trésors, des colons, parfois des dangers. Un éclaireur (à cheval) en tire le meilleur parti et ne craint pas grand-chose.\n\nAstuce : clic droit sur un éclaireur → « Explorer automatiquement »."],
	"pionnier": ["Le pionnier",
		"Avec ses outils, il aménage le terrain :\n  P ou L : défricher une forêt, ou labourer une terre (+1 nourriture) ;\n  R : tracer une route (+1 à la production, déplacements plus rapides).\n\nChaque chantier consomme 20 outils. Le bois d'un défrichage va à la colonie voisine."],
	"eclaireur": ["L'éclaireur",
		"Rapide et curieux : il visite les villages (parler au chef), fouille les ruines, découvre la carte.\n\nClic droit → « Explorer automatiquement » pour qu'il explore tout seul."],
	"congres": ["Le Congrès continental",
		"Vos cloches (produites par les hommes d'État à l'hôtel de ville) attirent des pères fondateurs, qui donnent des avantages durables. Elles font aussi monter le sentiment rebelle.\n\nÀ 50 % de rebelles, une colonie gagne +1 par travailleur ; à 100 %, +2. Touche K : les activités du Congrès."],
	"entrepot": ["Entrepôt plein",
		"Au-delà de sa capacité (100, puis 200 et 300 avec l'entrepôt et son agrandissement), la marchandise est perdue en fin de tour.\n\nVendez le surplus en Europe, chargez-le dans un chariot, ou construisez une douane, qui vend toute seule."],
	"registre": ["Où sont mes unités ?",
		"Avec le temps, les unités s'éparpillent. Touche U : le registre des unités — leur lieu, leur état, un filtre par sorte, et « Voir » pour y aller.\n\nLe filtre « Unités qui ne font rien » montre ce qui attend vos ordres."],
	"portes": ["Les portes de la colonie",
		"En bas à gauche, les unités qui attendent aux portes. Laissez la souris immobile sur l'une d'elles : son infobulle dit ce qu'elle sait faire et comment.\n\nGlisser sur une case ou un bâtiment : elle entre travailler.  Clic : l'équiper (mousquets, chevaux, outils) ou lui reprendre son équipement.  Clic droit : ses ordres.  Glisser un habitant sur les portes : il sort."],
	"converti": ["Un converti",
		"Votre mission porte ses fruits : un Amérindien converti a rejoint la colonie la plus proche du village (jusqu'à 10 cases). Il attend aux portes.\n\nUn converti connaît la terre : +1 aux champs, à la pêche, aux fourrures et aux plantations. Dans un atelier, il ne fait pas mieux qu'un serviteur."],
	"independance": ["Vers l'indépendance",
		"Une de vos colonies compte plus de 50 % de rebelles. Quand l'ensemble de vos colonies le permet, vous pourrez déclarer l'indépendance (menu Diplomatie, touche D).\n\nPréparez-vous : le roi enverra son armée. Fortifiez vos colonies et armez vos colons."],
}

var jeu: Jeu


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu


static func actifs() -> bool:
	return ThemeJeu.reglage("conseils", true)


static func deja_vu(cle: String) -> bool:
	return cle in (ThemeJeu.reglage("conseils_vus", []) as Array)


static func _marquer_vu(cle: String) -> void:
	var vus: Array = (ThemeJeu.reglage("conseils_vus", []) as Array).duplicate()
	if not cle in vus:
		vus.append(cle)
		ThemeJeu.enregistrer_reglage("conseils_vus", vus)


## Remet tous les conseils à zéro (ils reviendront, chacun à son moment).
static func revoir_tout() -> void:
	ThemeJeu.enregistrer_reglage("conseils_vus", [])
	ThemeJeu.enregistrer_reglage("conseils", true)


## Montre le conseil « cle » s'il n'a pas encore été vu. Par défaut, il attend que la
## carte soit libre ; « parent » (un écran de colonie ou d'Europe) : il s'ouvre tout de
## suite par-dessus cet écran.
func montrer(cle: String, parent: Node = null) -> void:
	if not actifs() or deja_vu(cle) or not TEXTES.has(cle):
		return
	_marquer_vu(cle)
	if parent != null:
		_fenetre(cle, parent)
	else:
		jeu.sur_la_carte(func() -> void: _fenetre(cle, jeu))


func _fenetre(cle: String, parent: Node) -> void:
	if not actifs():
		return
	var fenetre := AcceptDialog.new()
	fenetre.title = "Conseil — " + TEXTES[cle][0]
	fenetre.dialog_text = TEXTES[cle][1]
	fenetre.dialog_autowrap = true          # le texte va à la ligne tout seul
	fenetre.ok_button_text = "Compris"
	fenetre.add_button("Ne plus afficher les conseils", true, "couper")
	fenetre.custom_action.connect(func(_a: StringName) -> void:
		ThemeJeu.enregistrer_reglage("conseils", false)
		jeu.afficher_message("Conseils coupés (Jeu → Conseils pour les rétablir).")
		fenetre.queue_free())
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	parent.add_child(fenetre)
	fenetre.popup_centered(Vector2i(660, 0))
