## Le BROUILLARD DE GUERRE : quelles cases le joueur a déjà vues.
##
## On garde une petite image d'un pixel par case (blanc = exploré). Elle sert à la fois
## de mémoire (est_explore) et de texture : agrandie ×32 et passée dans le shader
## brouillard.gdshader, elle recouvre la carte d'un voile sombre au bord tramé.
class_name Brouillard
extends Sprite2D

const SHADER := preload("res://shaders/brouillard.gdshader")

var _image: Image
var _texture: ImageTexture


## À appeler une fois la carte connue : tout est inexploré au départ.
func initialiser(largeur: int, hauteur: int, taille_case: int) -> void:
	# FORMAT_L8 : une seule valeur par pixel (luminance), de 0 à 255. Tout à 0 = noir.
	_image = Image.create_empty(largeur, hauteur, false, Image.FORMAT_L8)
	_texture = ImageTexture.create_from_image(_image)
	texture = _texture
	centered = false
	scale = Vector2(taille_case, taille_case)   # 1 pixel de texture = 1 case
	# Filtrage linéaire : c'est lui qui crée le dégradé entre deux cases (voir le shader).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("taille_case", float(taille_case))
	material = mat


func est_explore(case: Vector2i) -> bool:
	return _image.get_pixelv(case).r > 0.5


## Révèle les cases autour de « centre », dans un carré de côté 2 × rayon + 1.
func reveler(centre: Vector2i, rayon: int) -> void:
	var change := false
	for y in range(centre.y - rayon, centre.y + rayon + 1):
		for x in range(centre.x - rayon, centre.x + rayon + 1):
			if x < 0 or y < 0 or x >= _image.get_width() or y >= _image.get_height():
				continue
			if _image.get_pixel(x, y).r < 0.5:
				_image.set_pixel(x, y, Color.WHITE)
				change = true
	if change:
		# On renvoie l'image modifiée à la carte graphique (même taille, même format).
		_texture.update(_image)


## Les octets de l'image d'exploration (pour la sauvegarde).
func donnees() -> PackedByteArray:
	return _image.get_data()


## Remet une exploration sauvegardée (même taille de carte).
func restaurer(octets: PackedByteArray) -> void:
	_image = Image.create_from_data(_image.get_width(), _image.get_height(), false, Image.FORMAT_L8, octets)
	_texture.update(_image)
