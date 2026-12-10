extends Camera2D
## Cámara de nivel estilo "screen-lock" (beat 'em up cooperativo).
##
## LIBRE:     sigue el punto medio de los jugadores vivos, avanza y retrocede.
## BLOQUEADO: se desliza hasta el centro de la arena y se queda fija hasta
##            que el combate termina (bloquear() / desbloquear()).
##
## En ambos modos los bordes visibles de la pantalla son paredes sólidas
## (StaticBody2D) que solo chocan con los jugadores: los enemigos pueden
## entrar desde fuera de cámara sin quedar atrapados.

signal bloqueada(centro_x: float)
signal desbloqueada

enum Modo { LIBRE, BLOQUEADO }

## Capa física exclusiva de las paredes de cámara (6 = "LimiteCamara").
## Se añade sola a la máscara de cada jugador.
const CAPA_LIMITE_CAMARA := 6
## Una pared "apagada" se aparca lejos en lugar de desactivarse: al reactivar
## un cuerpo, la física usa un paso con su posición vieja y empuja a quien esté ahí.
const APARCADA := Vector2(0, -100000)

@export var anticipacion_horizontal: float = 24.0
## Velocidad del deslizamiento hacia la arena al bloquear o al soltarla.
@export_range(1.0, 30.0, 0.5) var suavizado_transicion: float = 4.0
## Distancia mínima entre el centro del jugador y el borde de la pantalla.
@export var margen_borde: float = 12.0
@export var grosor_pared: float = 32.0

var modo: Modo = Modo.LIBRE
var centro_bloqueo_x: float = 0.0
var jugadores: Array[Node2D] = []

var _suavizado_libre: float = 12.0
var _tween_suavizado: Tween
var _saltar_pendiente := false
## La posición en pantalla solo es fiable tras un _process con la cámara activa.
var _lista := false
var _pared_izquierda: StaticBody2D
var _pared_derecha: StaticBody2D


func _ready() -> void:
	_pared_izquierda = _crear_pared("Pared Camara Izquierda")
	_pared_derecha = _crear_pared("Pared Camara Derecha")


func _crear_pared(nombre: String) -> StaticBody2D:
	var pared := StaticBody2D.new()
	pared.name = nombre
	pared.top_level = true # no hereda el transform de la cámara
	pared.global_position = APARCADA # hasta el primer paso de física
	pared.collision_layer = 0
	pared.collision_mask = 0
	pared.set_collision_layer_value(CAPA_LIMITE_CAMARA, true)
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(grosor_pared, 4000.0)
	forma.shape = rect
	pared.add_child(forma)
	add_child(pared)
	return pared


## El nivel llama a esto cada frame con los jugadores vivos.
func seguir(vivos: Array[Node2D]) -> void:
	jugadores = vivos
	if not enabled or not is_current():
		_lista = false
	elif not _lista:
		_lista = true
		_saltar_pendiente = true
	if vivos.is_empty():
		return
	var suma := Vector2.ZERO
	for j in vivos:
		suma += j.global_position
		if j is CollisionObject2D and not j.get_collision_mask_value(CAPA_LIMITE_CAMARA):
			j.set_collision_mask_value(CAPA_LIMITE_CAMARA, true)
	var medio := suma / vivos.size()
	if modo == Modo.BLOQUEADO:
		global_position = Vector2(centro_bloqueo_x, medio.y)
	else:
		global_position = medio + Vector2(anticipacion_horizontal, 0)
	if _saltar_pendiente:
		_saltar_pendiente = false
		reset_smoothing()


## Fija la cámara en una arena. Sin centro (NAN) se bloquea donde está.
func bloquear(centro_x: float = NAN) -> void:
	if is_nan(centro_x):
		centro_x = get_screen_center_position().x
	if _tween_suavizado and _tween_suavizado.is_valid():
		_tween_suavizado.kill() # aún volvía del bloqueo anterior
	elif modo == Modo.LIBRE:
		_suavizado_libre = position_smoothing_speed
	centro_bloqueo_x = centro_x
	modo = Modo.BLOQUEADO
	position_smoothing_speed = suavizado_transicion
	bloqueada.emit(centro_x)


func desbloquear() -> void:
	if modo == Modo.LIBRE:
		return
	modo = Modo.LIBRE
	position_smoothing_speed = suavizado_transicion
	# Al terminar la transición se recupera el seguimiento rápido.
	_tween_suavizado = create_tween()
	_tween_suavizado.tween_property(self, "position_smoothing_speed", _suavizado_libre, 0.8)
	desbloqueada.emit()


func esta_bloqueada() -> bool:
	return modo == Modo.BLOQUEADO


## Bordes izquierdo y derecho de lo que se ve ahora (ya suavizado y con límites).
func bordes_visibles() -> Vector2:
	var mitad := get_viewport_rect().size.x * 0.5 / zoom.x
	var centro := get_screen_center_position().x
	return Vector2(centro - mitad, centro + mitad)


func _physics_process(_delta: float) -> void:
	if not enabled or not _lista:
		_colocar_pared(_pared_izquierda, 0.0, false)
		_colocar_pared(_pared_derecha, 0.0, false)
		return
	var bordes := bordes_visibles()
	# En modo libre, al llegar al final del nivel la pared de cámara se apaga y
	# mandan las paredes del propio nivel (así se puede entrar en ZonaSalida).
	var libre := modo == Modo.LIBRE
	var usar_izq := not (libre and bordes.x <= limit_left + 1)
	var usar_der := not (libre and bordes.y >= limit_right - 1)

	if libre:
		# Las paredes impiden salir caminando: si alguien está fuera es porque
		# se le colocó ahí (partida cargada, reaparición...). La cámara salta.
		for j in jugadores:
			if is_instance_valid(j) and (j.global_position.x < bordes.x or j.global_position.x > bordes.y):
				_saltar_pendiente = true
				usar_izq = false
				usar_der = false
				break
	else:
		# Bloqueada: los rezagados se arrastran dentro de la arena.
		for j in jugadores:
			if not is_instance_valid(j):
				continue
			var x := j.global_position.x
			if x < bordes.x + margen_borde:
				j.global_position.x = bordes.x + margen_borde
			elif x > bordes.y - margen_borde:
				j.global_position.x = bordes.y - margen_borde

	_colocar_pared(_pared_izquierda, bordes.x - grosor_pared * 0.5, usar_izq)
	_colocar_pared(_pared_derecha, bordes.y + grosor_pared * 0.5, usar_der)


func _colocar_pared(pared: StaticBody2D, x: float, activa: bool) -> void:
	pared.global_position = Vector2(x, get_screen_center_position().y) if activa else APARCADA
