extends CanvasLayer

## Aparece cuando caen todos los jugadores del nivel. Pausa el juego y ofrece
## reiniciar el nivel o volver al menú principal.

@export var duracion_aparicion: float = 0.6

@onready var sombra: ColorRect = $Sombra
@onready var cartel: Control = $"Centro Derrota"
@onready var boton_reiniciar: BaseButton = $"Centro Derrota/Cartel Derrota/Boton Reiniciar"
@onready var boton_menu: BaseButton = $"Centro Derrota/Cartel Derrota/Boton Menu"
@onready var estado: Label = $"Centro Derrota/Cartel Derrota/Estado Derrota"

var mostrada := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	estado.text = ""
	boton_reiniciar.pressed.connect(_reiniciar)
	boton_menu.pressed.connect(_ir_al_menu)


func mostrar() -> void:
	if mostrada:
		return
	mostrada = true
	visible = true
	sombra.modulate.a = 0.0
	cartel.modulate.a = 0.0
	var aparicion := create_tween().set_parallel()
	aparicion.tween_property(sombra, "modulate:a", 1.0, duracion_aparicion)
	aparicion.tween_property(cartel, "modulate:a", 1.0, duracion_aparicion)
	await aparicion.finished
	get_tree().paused = true
	boton_reiniciar.grab_focus()


func _reiniciar() -> void:
	boton_reiniciar.disabled = true
	var resultado := Progreso.reiniciar_nivel()
	if resultado != OK:
		boton_reiniciar.disabled = false
		estado.text = "NO SE PUDO REINICIAR. ERROR: %s" % resultado


func _ir_al_menu() -> void:
	Ajustes.introduccion_vista = true
	var resultado := Ajustes.cambiar_escena(Ajustes.MENU)
	if resultado != OK:
		estado.text = "NO SE PUDO ABRIR EL MENÚ. ERROR: %s" % resultado
