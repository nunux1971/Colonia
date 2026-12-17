## TEST « les ordres dans la colonie » (0.18.0) :
##   - une unité qu'on équipe ou qu'on déséquipe perd ses ordres (le pionnier fortifié en
##     attendant ses outils n'est plus fortifié quand il les reçoit) ;
##   - le jeton d'une unité fortifiée ou en sentinelle porte son fanion (F, S…).
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_ordres_colonie.tscn (F6).
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	await get_tree().process_frame
	_tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


## Une colonie à nous, sur une case de terre libre.
func _colonie() -> Colonie:
	for y in range(4, jeu.carte.hauteur - 4):
		for x in range(4, jeu.carte.largeur - 4):
			var v := Vector2i(x, y)
			if jeu.rivaux._site_possible(v) and jeu.colonie_quelconque_en(v) == null \
					and jeu.unite_rivale_en(v) == null and jeu.unites_en(v).is_empty():
				var libre := true
				for c in jeu.colonies_rivales:
					if Rivaux._distance(c.case, v) < 3:
						libre = false
				if libre:
					var colon := jeu.creer_unite("colon", v)
					jeu._fonder_ici(colon)
					return jeu.colonie_en(v)
	return null


## Le fanion posé sur un jeton d'unité (sa lettre), ou "" s'il n'y en a pas.
func _lettre_du_jeton(j: Control) -> String:
	for enfant in j.get_children():
		if enfant is PanelContainer:
			for l in enfant.get_children():
				if l is Label:
					return (l as Label).text
	return ""


func _tests() -> void:
	var c := _colonie()
	verifier("une colonie est fondée", c != null)
	if c == null:
		return
	c.entrepot["Outils"] = 300
	c.entrepot["Mousquets"] = 200
	c.entrepot["Chevaux"] = 200

	# --- un colon fortifié aux portes reçoit des outils : il n'est plus fortifié
	var p := jeu.creer_unite("colon", c.case)
	p.fortifie = true
	verifier("le colon est fortifié", p.fortifie and p.lettre_ordres() == "F")
	var message := c.equiper(p, "Outils")
	verifier("avec des outils, c'est un pionnier", p.type == "pionnier", message)
	verifier("le pionnier n'est plus fortifié", not p.fortifie)

	# --- un pionnier fortifié qui complète ses outils : pareil
	p.outils = 20
	p.fortifie = true
	c.equiper(p, "Outils")
	verifier("en complétant ses outils, il n'est plus fortifié", not p.fortifie and p.outils > 20,
			"outils %d" % p.outils)

	# --- un soldat en sentinelle qui rend ses mousquets
	var s := jeu.creer_unite("soldat", c.case)
	s.sentinelle = true
	c.desequiper(s, "Mousquets")
	verifier("déséquipé, il n'est plus en sentinelle", s.type == "colon" and not s.sentinelle)

	# --- un colon fortifié qui monte à cheval
	var e := jeu.creer_unite("colon", c.case)
	e.fortifie = true
	c.equiper(e, "Chevaux")
	verifier("à cheval, il n'est plus fortifié", e.type == "eclaireur" and not e.fortifie)

	# --- un équipement refusé ne touche pas aux ordres
	var r := jeu.creer_unite("soldat", c.case)
	r.fortifie = true
	c.equiper(r, "Outils")             # un soldat ne prend pas d'outils
	verifier("équipement refusé : il reste fortifié", r.fortifie and r.type == "soldat")

	# --- le message de l'écran de la colonie le dit
	var m := jeu.creer_unite("colon", c.case)
	m.sentinelle = true
	verifier("le message dit que les ordres sont annulés",
			jeu.ecran_colonie._ordres_perdus(m, "en sentinelle") == "" , "(pas encore équipé)")
	c.equiper(m, "Mousquets")
	verifier("après l'équipement : « Ses ordres (en sentinelle) sont annulés. »",
			"annulés" in jeu.ecran_colonie._ordres_perdus(m, "en sentinelle"))

	# --- les jetons : un fanion F, S… ou rien
	var f := jeu.creer_unite("soldat", c.case)
	f.fortifie = true
	var g := jeu.creer_unite("colon", c.case)
	g.sentinelle = true
	var libre := jeu.creer_unite("colon", c.case)
	var jf: Control = jeu.ecran_colonie._jeton_unite(f, null)
	var jg: Control = jeu.ecran_colonie._jeton_unite(g, null)
	var jl: Control = jeu.ecran_colonie._jeton_unite(libre, null)
	verifier("jeton d'une unité fortifiée : fanion F", _lettre_du_jeton(jf) == "F", _lettre_du_jeton(jf))
	verifier("jeton d'une unité en sentinelle : fanion S", _lettre_du_jeton(jg) == "S", _lettre_du_jeton(jg))
	verifier("jeton d'une unité sans ordres : pas de fanion", _lettre_du_jeton(jl) == "")
	verifier("l'infobulle dit « fortifié »", "fortifié" in jf.tooltip_text, jf.tooltip_text)
	jeu.ouvrir_colonie(c)              # (l'aide des portes a besoin de l'écran ouvert)
	verifier("l'aide des portes dit « en sentinelle »", "en sentinelle" in jeu.ecran_colonie._aide_portes(g))
	for j in [jf, jg, jl]:
		j.free()
