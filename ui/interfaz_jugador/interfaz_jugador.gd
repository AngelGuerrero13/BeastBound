extends Control

const CORAZONES_POR_FILA := 5
## Píxeles que crece la tabla por cada fila extra de corazones.
const ALTO_FILA := 10.0
const BRILLO_PULSO := Color(1.50, 1.44, 1.40)
const DURACION_PULSO := 1.25

@export var textura_corazon_lleno: Texture2D
@export var textura_corazon_mitad: Texture2D
@export var textura_corazon_vacio: Texture2D
## Tope de corazones dibujados, para que una vida enorme de prueba no tape la pantalla.
@export var limite_corazones: int = 30

@onready var retrato: TextureRect = $"Interfaz/Retrato Personaje"
@onready var anillo_definitiva: TextureProgressBar = $"Interfaz/Anillo Definitiva"
@onready var anillo_recarga: TextureProgressBar = $"Interfaz/Anillo Recarga"
@onready var barra_cargado: TextureProgressBar = $"Interfaz/Marco Vida/Barra Cargado"
@onready var marco_vida: NinePatchRect = $"Interfaz/Marco Vida"
@onready var corazones_ui: HFlowContainer = $"Interfaz/Marco Vida/Corazones Vida"
@onready var alto_tabla: float = marco_vida.size.y
@onready var aviso_definitiva: Control = $"Interfaz/Definitiva Lista"
@onready var eco_anillo: TextureRect = $"Interfaz/Definitiva Lista/Eco"
@onready var chispas: Node2D = $"Interfaz/Definitiva Lista/Chispas"

var jugador_vinculado: Node = null
var vida_maxima_mostrada := 0
var animacion_aviso: Tween
var animacion_pulso: Tween

func _process(_delta: float) -> void:
	if not is_instance_valid(jugador_vinculado):
		_actualizar_aviso_definitiva(false)
		return
	anillo_definitiva.value = jugador_vinculado.progreso_definitiva()
	anillo_recarga.value = jugador_vinculado.progreso_recarga()
	anillo_recarga.visible = anillo_recarga.value < 1.0
	barra_cargado.value = jugador_vinculado.progreso_cargado()
	_actualizar_aviso_definitiva(jugador_vinculado.definitiva_lista())
	# La vida máxima puede cambiar en plena partida (mejoras, Inspector remoto).
	if jugador_vinculado.vida_maxima != vida_maxima_mostrada:
		actualizar_corazones(jugador_vinculado.vida)

func vincular(jugador: Node) -> void:
	if jugador != jugador_vinculado:
		if is_instance_valid(jugador_vinculado):
			jugador_vinculado.vida_cambiada.disconnect(actualizar_corazones)
			jugador_vinculado.ha_muerto.disconnect(_al_morir)
		_actualizar_aviso_definitiva(false)
	jugador_vinculado = jugador
	show()
	modulate = Color.WHITE
	
	if jugador.retrato:
		retrato.texture = jugador.retrato
	if jugador.anillo_definitiva:
		anillo_definitiva.texture_progress = jugador.anillo_definitiva
	eco_anillo.texture = anillo_definitiva.texture_progress
		
	if not jugador.vida_cambiada.is_connected(actualizar_corazones):
		jugador.vida_cambiada.connect(actualizar_corazones)
	if not jugador.ha_muerto.is_connected(_al_morir):
		jugador.ha_muerto.connect(_al_morir)
		
	actualizar_corazones(jugador.vida)


func _actualizar_aviso_definitiva(lista: bool) -> void:
	if aviso_definitiva.visible == lista:
		return
	if not lista:
		if animacion_aviso:
			animacion_aviso.kill()
		if animacion_pulso:
			animacion_pulso.kill()
		aviso_definitiva.hide()
		anillo_definitiva.tint_progress = Color.WHITE
		return

	eco_anillo.scale = Vector2.ONE
	eco_anillo.modulate.a = 0.84
	chispas.scale = Vector2(0.78, 0.78)
	chispas.modulate.a = 0.0
	anillo_definitiva.tint_progress = Color(1.8, 1.65, 1.5)
	aviso_definitiva.show()

	animacion_aviso = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animacion_aviso.tween_property(eco_anillo, "scale", Vector2(1.2, 1.2), 0.46)
	animacion_aviso.tween_property(eco_anillo, "modulate:a", 0.0, 0.46)
	animacion_aviso.tween_property(chispas, "scale", Vector2(1.18, 1.18), 0.5)
	animacion_aviso.tween_property(chispas, "modulate:a", 1.0, 0.12)
	animacion_aviso.tween_property(chispas, "modulate:a", 0.0, 0.3).from(1.0).set_delay(0.21)
	animacion_aviso.tween_property(anillo_definitiva, "tint_progress", BRILLO_PULSO, 0.46)
	animacion_aviso.finished.connect(_iniciar_pulso)


func _iniciar_pulso() -> void:
	animacion_pulso = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animacion_pulso.tween_property(anillo_definitiva, "tint_progress", Color.WHITE, DURACION_PULSO)
	animacion_pulso.tween_property(anillo_definitiva, "tint_progress", BRILLO_PULSO, DURACION_PULSO)

## Cada corazón son 2 de vida máxima. La escena trae los 5 del máximo previsto por
## personaje; con más vida se añaden corazones en filas nuevas y la tabla crece.
func actualizar_corazones(vida: int) -> void:
	if not is_instance_valid(jugador_vinculado):
		return

	vida_maxima_mostrada = jugador_vinculado.vida_maxima
	var total := clampi(ceili(vida_maxima_mostrada / 2.0), 1, limite_corazones)
	while corazones_ui.get_child_count() < total:
		var nuevo := corazones_ui.get_child(0).duplicate() as TextureRect
		nuevo.name = "Corazon %d" % (corazones_ui.get_child_count() + 1)
		corazones_ui.add_child(nuevo)

	var filas := ceili(float(total) / CORAZONES_POR_FILA)
	marco_vida.size.y = alto_tabla + (filas - 1) * ALTO_FILA

	for i in corazones_ui.get_child_count():
		var icono := corazones_ui.get_child(i) as TextureRect
		icono.visible = i < total

		if vida >= (i * 2) + 2:
			icono.texture = textura_corazon_lleno
		elif vida == (i * 2) + 1:
			icono.texture = textura_corazon_mitad
		else:
			icono.texture = textura_corazon_vacio

func _al_morir() -> void:
	_actualizar_aviso_definitiva(false)
	anillo_definitiva.value = 0.0
	anillo_recarga.hide()
	barra_cargado.value = 0.0
	modulate = Color(0.4, 0.4, 0.4, 0.7)
