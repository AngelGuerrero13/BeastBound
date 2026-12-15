extends CanvasLayer

signal terminado

enum Tipo { PANTALLA, VENTANA, ACCION }

@onready var velo: ColorRect = $Velo

var ocupado := false


func _ready() -> void:
	set_process_input(false)


func pasar(accion: Callable, tipo: Tipo = Tipo.PANTALLA, al_terminar: Callable = Callable()) -> void:
	if ocupado:
		return
	ocupado = true
	velo.modulate.a = 0.0
	velo.show()
	set_process_input(true)
	_poner_al_frente.call_deferred()

	var opacidad := 1.0
	var entrada := 0.26
	var salida := 0.34
	match tipo:
		Tipo.VENTANA:
			opacidad = 0.68
			entrada = 0.17
			salida = 0.23
		Tipo.ACCION:
			opacidad = 0.31
			entrada = 0.115
			salida = 0.20

	await _animar(opacidad, entrada).finished
	if accion.is_valid():
		accion.call()
	# Mantiene el velo durante el cambio de escena y la distribución de sus controles.
	await get_tree().process_frame
	await get_tree().process_frame
	_poner_al_frente()
	await _animar(0.0, salida).finished
	velo.hide()
	set_process_input(false)
	if al_terminar.is_valid():
		al_terminar.call()
	ocupado = false
	terminado.emit()


func _poner_al_frente() -> void:
	# Los eventos de entrada se reparten desde el último hijo del viewport.
	get_parent().move_child(self, -1)


func _animar(opacidad: float, duracion: float) -> Tween:
	var animacion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animacion.tween_property(velo, "modulate:a", opacidad, duracion)
	return animacion


func _input(_evento: InputEvent) -> void:
	get_viewport().set_input_as_handled()
