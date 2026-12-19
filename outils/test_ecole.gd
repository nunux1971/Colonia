## TEST « l'école » (0.18.1) : un maître sans élève (ni colon libre, ni serviteur, ni petit
## criminel dans la colonie) le signale UNE fois, puis se tait ; il reprend dès qu'un
## élève arrive, et le signale de nouveau quand il n'y en a plus.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_ecole.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


## Les annonces de « tours » tours d'école, mises bout à bout.
func _tours(c: Colonie, tours: int) -> Array[String]:
	var toutes: Array[String] = []
	for i in tours:
		toutes.append_array(c._enseigner())
	return toutes


func _compter(annonces: Array[String], texte: String) -> int:
	return annonces.filter(func(a: String) -> bool: return texte in a).size()


func _ready() -> void:
	var c := Colonie.new("Essai", Vector2i(5, 5), Color(0.2, 0.3, 0.8), 0)
	add_child(c)
	c.construits.append("ecole")
	var maitre := Habitant.new()
	maitre.specialite = "fermier"
	c.habitants.append(maitre)
	verifier("le fermier entre à l'école", c.affecter_batiment(maitre, "ecole") == "")
	var expert := Habitant.new()
	expert.specialite = "charpentier"           # un autre expert : pas un élève
	c.habitants.append(expert)

	# --- personne à former : une annonce, une seule, au bout de la leçon
	var d := Regles.DUREE_ENSEIGNEMENT
	var annonces := _tours(c, d - 1)
	verifier("pendant la leçon, rien n'est annoncé", annonces.is_empty(), str(annonces))
	annonces = _tours(c, 1)
	verifier("au bout de la leçon : « n'a plus d'élève »", _compter(annonces, "n'a plus d'élève") == 1, str(annonces))
	annonces = _tours(c, 10)
	verifier("ensuite, il ne le répète pas", annonces.is_empty(), str(annonces))
	verifier("l'infobulle peut le dire", "n'a plus d'élève" in c.raison_maitre_inactif(maitre))

	# --- un serviteur arrive : il est formé tout de suite (le maître attendait)
	var serviteur := Habitant.new()
	serviteur.specialite = "serviteur"
	c.habitants.append(serviteur)
	verifier("avec un élève, le maître n'est plus inactif", c.raison_maitre_inactif(maitre) == "")
	annonces = _tours(c, 1)
	verifier("le serviteur devient colon libre aussitôt", serviteur.specialite == "" \
			and _compter(annonces, "devient") == 1, str(annonces))
	annonces = _tours(c, d)
	verifier("puis le colon libre devient fermier", serviteur.specialite == "fermier", str(annonces))
	annonces = _tours(c, d)
	verifier("plus d'élève : il le signale de nouveau, une fois",
			_compter(annonces, "n'a plus d'élève") == 1, str(annonces))

	# --- une ancienne sauvegarde : un maître qui attendait déjà (enseignement = DUREE)
	maitre.enseignement = d
	annonces = _tours(c, 3)
	verifier("ancienne sauvegarde : il le signale une fois", _compter(annonces, "n'a plus d'élève") == 1,
			str(annonces))

	c.queue_free()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
