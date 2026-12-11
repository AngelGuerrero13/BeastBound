extends AnimatedSprite2D

## Aura verde de la definitiva del mago. Se pone a los pies de un personaje,
## se reproduce una vez y desaparece sola.
## Este nodo es la mitad de atrás del aura (se dibuja detrás del personaje) y su hijo
## "Aura Delante" la mitad de delante (encima del personaje): así queda rodeado por ella.

@onready var delante: AnimatedSprite2D = $"Aura Delante"

func _ready() -> void:
	animation_finished.connect(queue_free)
	play("default")
	delante.play("default")

## Crea un aura bajo los pies de personaje y la deja como hija suya, para que lo siga.
static func poner_en(escena: PackedScene, personaje: Node2D) -> void:
	if escena == null or not is_instance_valid(personaje):
		return
	var aura: Node2D = escena.instantiate()
	aura.position = Vector2(0.0, _altura_pies(personaje))
	personaje.add_child(aura)

## Altura de los pies dentro del personaje: el borde de abajo de su dibujo visible
## (Imagen Personaje y sus hijos) o su "Colision Sombra", lo que esté más abajo.
## No se usa el nodo Sombra porque en varias clases no está en los pies.
static func _altura_pies(personaje: Node2D) -> float:
	var pies := -INF
	var colision := personaje.get_node_or_null("Colision Sombra") as Node2D
	if colision:
		pies = colision.position.y
	var imagen := personaje.get_node_or_null("Imagen Personaje")
	if imagen:
		var dibujos: Array = [imagen]
		dibujos.append_array(imagen.find_children("*", "AnimatedSprite2D", true, false))
		for dibujo in dibujos:
			var abajo = _borde_inferior(dibujo)
			if abajo != null:
				# 2 px de margen: los cuadros suelen dejar una fila vacía bajo los pies.
				pies = maxf(pies, personaje.to_local(dibujo.to_global(Vector2(0.0, abajo))).y - 2.0)
	return pies if pies > -INF else 0.0

## Borde inferior (en coordenadas del propio nodo) de lo que dibuja, o null si no dibuja nada.
static func _borde_inferior(dibujo: Node):
	if dibujo is Sprite2D and dibujo.texture and dibujo.visible:
		return dibujo.get_rect().end.y
	if dibujo is AnimatedSprite2D and dibujo.sprite_frames and dibujo.visible \
			and dibujo.sprite_frames.has_animation(dibujo.animation) \
			and dibujo.sprite_frames.get_frame_count(dibujo.animation) > 0:
		var cuadro: Texture2D = dibujo.sprite_frames.get_frame_texture(dibujo.animation, dibujo.frame)
		if cuadro:
			var alto := cuadro.get_size().y
			return dibujo.offset.y + (alto * 0.5 if dibujo.centered else alto)
	return null
