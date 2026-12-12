## La CARTE VIVANTE : la houle sur la mer, l'écume le long des côtes et les ombres de nuages
## qui glissent sur la carte (tout est dans shaders/carte_vivante.gdshader).
##
## Ce nœud est une image minuscule (1 pixel par case) agrandie ×32 comme le brouillard.
## Canal vert : 1 sur la terre, 0,5 sur l'eau qui touche la terre, 0 au large ; une fois
## lissée par le filtrage linéaire, cette valeur dit au shader où est le rivage.
class_name CarteVivante
extends Sprite2D

const SHADER := preload("res://shaders/carte_vivante.gdshader")


func preparer(carte: DonneesCarte) -> void:
	var image := Image.create_empty(carte.largeur, carte.hauteur, false, Image.FORMAT_RGB8)
	for y in carte.hauteur:
		for x in carte.largeur:
			var v := 1.0
			if carte.est_eau(x, y):
				v = 0.5 if _touche_terre(carte, x, y) else 0.0
			image.set_pixel(x, y, Color(0, v, 0))
	texture = ImageTexture.create_from_image(image)
	centered = false
	scale = Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("taille_case", float(RenduCarte.TAILLE))
	material = mat


static func _touche_terre(carte: DonneesCarte, x: int, y: int) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var nx: int = x + dx
			var ny: int = y + dy
			if carte.dans_la_carte(nx, ny) and not carte.est_eau(nx, ny):
				return true
	return false
