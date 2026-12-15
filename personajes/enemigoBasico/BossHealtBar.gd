@tool
extends CanvasLayer

## Barra de vida del jefe en el borde inferior de la pantalla. El jefe la
## configura y la actualiza; mostrar() la hace subir desde abajo la primera vez.

## Imagen con 3 barras apiladas (llena, a la mitad, vacía). El fondo usa la
## barra vacía y el relleno solo la pista verde de la llena; sus recortes están
## en las Region de Barra Vida Jefe (ver su descripción). Cambiarla aquí
## actualiza ambas, también en el editor.
@export var imagen_barra: Texture2D:
	set(nueva):
		imagen_barra = nueva
		_aplicar_imagen()

## Duración de la entrada desde abajo.
@export var duracion_entrada: float = 0.45

@onready var barra: TextureProgressBar = $"Barra Vida Jefe"

var mostrada := false
var _posicion_final := Vector2.ZERO

func _ready() -> void:
	_aplicar_imagen()
	if Engine.is_editor_hint():
		return
	_posicion_final = barra.position

func _aplicar_imagen() -> void:
	if imagen_barra == null or not is_inside_tree():
		return
	var nodo := get_node_or_null("Barra Vida Jefe") as TextureProgressBar
	if nodo == null:
		return
	for textura in [nodo.texture_under, nodo.texture_progress]:
		if textura is AtlasTexture and textura.atlas != imagen_barra:
			textura.atlas = imagen_barra

func configurar(vida_maxima: int, vida_actual: int) -> void:
	barra.max_value = vida_maxima
	barra.value = vida_actual

func actualizar_vida(nueva_vida: int) -> void:
	barra.value = nueva_vida

## Aparece una sola vez, subiendo desde fuera de la pantalla.
func mostrar() -> void:
	if mostrada:
		return
	mostrada = true
	visible = true
	barra.position = _posicion_final + Vector2(0, 60)
	barra.modulate.a = 0.0
	var entrada := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	entrada.tween_property(barra, "position", _posicion_final, duracion_entrada)
	entrada.tween_property(barra, "modulate:a", 1.0, duracion_entrada * 0.6)
