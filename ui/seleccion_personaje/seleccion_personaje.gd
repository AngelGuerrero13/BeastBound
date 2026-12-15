extends Control

const CARGA = preload("res://ui/carga.tscn")

enum Inicio { ELECCION, SELLANDO, CUENTA, SALIDA }

@onready var paneles = $Paneles.get_children()

@onready var mensaje_inicio = $MensajeInicio

@onready var icono_aceptar_global = $BotonAceptar/AnimacionBotones1
@onready var icono_volver_global = $BotonVolver/AnimacionBotones2

var jugadores_activos = []
var jugadores_listos = {}

@onready var cuenta_atras: Control = $"Cuenta Atras"
@onready var animacion_cuenta: AnimationPlayer = $"Animacion Cuenta"
@onready var numero_cuenta: Label = $"Cuenta Atras/Placa/Numero"
@onready var fundido: ColorRect = $"Fundido Salida"

var estado_inicio := Inicio.ELECCION

func _ready():
	mensaje_inicio.hide()
	
	for panel in paneles:
		panel.jugador_salio.connect(_on_jugador_salio)
		panel.jugador_listo.connect(_on_jugador_listo)
		panel.animacion_confirmacion.animation_finished.connect(_al_terminar_confirmacion)
	animacion_cuenta.animation_finished.connect(_al_terminar_cuenta)
		
	var mandos_conectados = Input.get_connected_joypads()
	
	if mandos_conectados.size() > 0:
		actualizar_iconos_globales(mandos_conectados[0])
	else:
		actualizar_iconos_globales(-1)

func comprobar_inicio_juego() -> void:
	if estado_inicio != Inicio.ELECCION or jugadores_activos.is_empty():
		return
	if jugadores_listos.size() != jugadores_activos.size():
		return
	estado_inicio = Inicio.SELLANDO
	mensaje_inicio.hide()
	_recibir_entrada_en_paneles(false)
	_empezar_cuenta_si_listos()


func _al_terminar_confirmacion(animacion: StringName) -> void:
	if animacion == &"Confirmar":
		_empezar_cuenta_si_listos.call_deferred()


func _empezar_cuenta_si_listos() -> void:
	if estado_inicio != Inicio.SELLANDO:
		return
	for panel in paneles:
		if panel.animacion_confirmacion.current_animation == &"Confirmar":
			return

	estado_inicio = Inicio.CUENTA
	cuenta_atras.show()
	animacion_cuenta.play(&"Cuenta")
	animacion_cuenta.advance(0.0)
	$"Sonido Cuenta".play()


func _recibir_entrada_en_paneles(activa: bool) -> void:
	for panel in paneles:
		panel.set_process_input(activa)


func _cancelar_inicio(panel = null) -> void:
	estado_inicio = Inicio.ELECCION
	animacion_cuenta.stop()
	$"Sonido Cuenta".stop()
	$"Sonido Salida".stop()
	fundido.modulate.a = 0.0
	cuenta_atras.hide()
	_recibir_entrada_en_paneles(true)
	if panel != null:
		panel.volver_a_elegir()
	else:
		jugadores_listos.clear()
		for participante in paneles:
			participante.volver_a_elegir(false)
		_actualizar_disponibles()


func _al_mostrar_go() -> void:
	if estado_inicio == Inicio.CUENTA:
		estado_inicio = Inicio.SALIDA


func _al_terminar_cuenta(animacion: StringName) -> void:
	if animacion != &"Cuenta" or estado_inicio != Inicio.SALIDA:
		return
	var arbol := get_tree()
	var carga = CARGA.instantiate()
	carga.fundir_mapa = true
	var resultado := arbol.change_scene_to_node(carga)
	if resultado == OK:
		# Conserva las estadísticas de los personajes que siguen en el equipo.
		for prefijo in Ajustes.jugadores_seleccionados:
			if jugadores_listos.get(prefijo) != Ajustes.jugadores_seleccionados[prefijo]:
				Progreso.jugadores.erase(prefijo)
		Ajustes.jugadores_seleccionados = jugadores_listos.duplicate()
		Ajustes.reanudar()
	else:
		carga.free()
		_cancelar_inicio()
		mensaje_inicio.text = "No se pudo abrir la pantalla de carga"
		mensaje_inicio.show()


func _input(event: InputEvent) -> void:
	if estado_inicio != Inicio.ELECCION:
		if estado_inicio != Inicio.SALIDA:
			if event is InputEventKey and event.pressed and not event.echo \
					and KEY_ESCAPE in [event.keycode, event.physical_keycode]:
				_cancelar_inicio()
			else:
				for panel in paneles:
					if not panel.prefijo_input.is_empty() and event.is_action_pressed(panel.prefijo_input + "_volver"):
						_cancelar_inicio(panel)
						break
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		actualizar_iconos_globales(-1)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		actualizar_iconos_globales(event.device)
	
	for i in range(1, 5):
		var prefijo = "p" + str(i)
		var accion_unirse = prefijo + "_unirse"
		
		if event.is_action_pressed(accion_unirse):
			if not jugadores_activos.has(prefijo):
				for panel in paneles:
					if panel.estado_actual == panel.Estado.ESPERANDO:
						jugadores_activos.append(prefijo)
						
						var dispositivo_real = -1
						
						if event is InputEventJoypadButton or event is InputEventJoypadMotion:
							dispositivo_real = event.device
						
						panel.iniciar_jugador(prefijo, dispositivo_real)
						break

func _on_jugador_salio(prefijo: String):
	jugadores_activos.erase(prefijo)

func _on_jugador_listo(prefijo: String, esta_listo: bool, indice: int = 0):
	if esta_listo:
		jugadores_listos[prefijo] = indice
	else:
		jugadores_listos.erase(prefijo)

	_actualizar_disponibles()
	comprobar_inicio_juego()


func _actualizar_disponibles() -> void:
	var personajes_reservados: Array = jugadores_listos.values()
	for panel in paneles:
		panel.actualizar_disponibles(personajes_reservados)

func actualizar_iconos_globales(device_id: int):
	var animacion = "teclado"
	
	if device_id != -1:
		var nombre_mando = Input.get_joy_name(device_id).to_lower()
		if "ps4" in nombre_mando or "ps5" in nombre_mando or "sony" in nombre_mando or "dual" in nombre_mando:
			animacion = "ps"
		elif "nintendo" in nombre_mando or "switch" in nombre_mando or "joy-con" in nombre_mando or "pro" in nombre_mando:
			animacion = "switch"
		else:
			animacion = "xbox"
			
	icono_aceptar_global.play(animacion)
	icono_volver_global.play(animacion)
