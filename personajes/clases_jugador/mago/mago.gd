extends "res://personajes/personajeBase/personaje_base.gd"

@export var escena_bola_magica: PackedScene
## Bola del ataque cargado; si está vacía se usa la normal agrandada.
@export var escena_bola_cargada: PackedScene

@export_group("Definitiva: Curación")
## Vida que recupera cada jugador curado (sin pasar de su vida_maxima).
@export var cantidad_curacion: int = 2
## Solo cura a los jugadores que estén a esta distancia o menos del mago.
@export var radio_curacion: float = 250.0
## Si está activo, el mago también se cura a sí mismo.
@export var curarse_a_si_mismo: bool = false
## Efecto que aparece a los pies del mago y de cada jugador curado.
@export var escena_aura: PackedScene

const AuraSanadora = preload("res://personajes/clases_jugador/mago/aura_sanadora.gd")

@onready var punto_disparo: Marker2D = $"Origen Disparo"
## Animaciones de la escena: idle; atacar (la bola sale en su cuadro 3);
## cargar (bucle 1-2-3-3-2-1 mientras se llena la barra); atacar_cargado (cuadros 4-9,
## la bola sale en la explosión) y definitiva (cura en su último cuadro).
@onready var animaciones: AnimationPlayer = $"Animaciones Personaje"

var _bola_pendiente := false
var _objetivo_pendiente: Node2D = null
var _cargada_pendiente := false
var _curacion_pendiente := false
var _hasta_sonido_movimiento := 0.0
var _hacia_derecha := true

func _ready() -> void:
	super()
	if apoyo_visual != null:
		_usar_apoyo_en_animaciones()
	animaciones.animation_started.connect(_orientar_sprite)
	animaciones.animation_finished.connect(_al_terminar_animacion)
	_orientar_sprite(&"idle")


func _usar_apoyo_en_animaciones() -> void:
	# Conserva las rutas de las animaciones editables en la escena.
	var biblioteca := animaciones.get_animation_library(&"").duplicate(true) as AnimationLibrary
	var ruta_sprite := get_path_to(sprite)
	for nombre in biblioteca.get_animation_list():
		var animacion := biblioteca.get_animation(nombre)
		for pista in animacion.get_track_count():
			var ruta := animacion.track_get_path(pista)
			if ruta.get_concatenated_names() == &"Imagen Personaje":
				animacion.track_set_path(pista, NodePath("%s:%s" % [ruta_sprite, ruta.get_concatenated_subnames()]))
	animaciones.remove_animation_library(&"")
	animaciones.add_animation_library(&"", biblioteca)
	animaciones.play(&"idle")


func voltear_hacia(dir_x: float) -> void:
	if is_zero_approx(dir_x):
		return
	_hacia_derecha = dir_x > 0.0
	_orientar_sprite(animaciones.assigned_animation)


func obtener_direccion_frente() -> Vector2:
	return Vector2.RIGHT if _hacia_derecha else Vector2.LEFT


func _orientar_sprite(animacion: StringName) -> void:
	# Los cuadros de hechizos dibujan la descarga hacia la derecha.
	match animacion:
		&"atacar", &"atacar_cargado", &"cargar", &"definitiva":
			sprite.flip_h = not _hacia_derecha
		_:
			sprite.flip_h = _hacia_derecha == sprite_mira_izquierda
	actualizar_offset_horizontal()


func _physics_process(delta: float) -> void:
	super(delta)
	var desplazandose := en_suelo and get_real_velocity().length_squared() > 4.0
	if animaciones.current_animation in [&"idle", &"caminar"]:
		if desplazandose:
			animaciones.play(&"caminar", -1, 1.0 / animaciones.speed_scale)
		else:
			animaciones.play(&"idle")
	if not desplazandose:
		_hasta_sonido_movimiento = 0.0
		return

	_hasta_sonido_movimiento -= delta
	if _hasta_sonido_movimiento <= 0.0:
		$"Desplazamiento Sapo".play()
		_hasta_sonido_movimiento = 0.56


func saltar() -> void:
	if not en_suelo:
		return
	super()
	reproducir_voz_de_salto($"Salto Sapo")


func recibir_dano(cantidad: int) -> void:
	var vida_anterior := vida
	super(cantidad)
	if vida > 0 and vida < vida_anterior:
		$"Dano Sapo".play()


func morir() -> void:
	var voz: AudioStreamPlayer2D = $"Caida Sapo"
	voz.reparent(get_parent())
	voz.finished.connect(voz.queue_free)
	voz.play()
	super()


func _process(delta: float) -> void:
	super(delta)
	_animar_carga()
	if definitiva_solicitada() and not _en_definitiva():
		gastar_definitiva()
		lanzar_definitiva()

## Empieza la animación "definitiva"; la curación llega en su último cuadro.
func lanzar_definitiva() -> void:
	esta_atacando = true
	velocity = Vector2.ZERO
	_curacion_pendiente = true
	animaciones.play("definitiva", -1, 1.0 / animaciones.speed_scale)
	animaciones.seek(0.0, true)

## Mientras se lanza la definitiva no se puede atacar ni cargar.
func _en_definitiva() -> bool:
	return _curacion_pendiente or animaciones.current_animation == "definitiva"

func manejar_ataque_normal() -> void:
	if not _en_definitiva():
		super()

func manejar_ataque_cargado(delta: float) -> void:
	if not _en_definitiva():
		super(delta)

## Definitiva: cura a los demás jugadores vivos que estén dentro de radio_curacion.
## La llama la pista de método de "definitiva". Devuelve cuántos jugadores curó.
func ejecutar_curacion() -> int:
	_curacion_pendiente = false
	AuraSanadora.poner_en(escena_aura, self)
	$"Curacion Sapo".play()
	var curados := 0
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if jugador == self and not curarse_a_si_mismo:
			continue
		if not is_instance_valid(jugador) or not ("vida" in jugador) or jugador.vida <= 0:
			continue
		if global_position.distance_to(jugador.global_position) > radio_curacion:
			continue
		var antes: int = jugador.vida
		jugador.vida = mini(jugador.vida + cantidad_curacion, jugador.vida_maxima)
		if jugador.vida != antes:
			jugador.vida_cambiada.emit(jugador.vida) # actualiza los corazones del HUD
			_destello_curacion(jugador)
			if jugador != self:
				AuraSanadora.poner_en(escena_aura, jugador)
			curados += 1
	return curados

## Parpadeo verde sobre el jugador curado.
func _destello_curacion(jugador: Node2D) -> void:
	var imagen := jugador.get("sprite") as CanvasItem
	if imagen == null:
		return
	var destello := imagen.create_tween()
	destello.tween_property(imagen, "modulate", Color(0.5, 1.6, 0.5), 0.15)
	destello.tween_property(imagen, "modulate", Color.WHITE, 0.35)

## Mientras se llena la barra del ataque cargado, "cargar" se repite en bucle
## (cuadros 1-2-3-3-2-1). Si se suelta antes de llenarla, vuelve a idle.
func _animar_carga() -> void:
	if esta_cargando and not ya_disparo_cargado:
		if animaciones.current_animation != "cargar":
			animaciones.play("cargar", -1, 1.0 / animaciones.speed_scale)
	elif animaciones.assigned_animation == "cargar":
		animaciones.play("idle")
		animaciones.seek(0.0, true)

func ejecutar_ataque_normal(objetivo: Node2D) -> void:
	_animar_ataque(objetivo, false)

func ejecutar_ataque_cargado(objetivo: Node2D) -> void:
	_animar_ataque(objetivo, true)

## Empieza la animación de ataque; la bola se dispara en _soltar_bola().
func _animar_ataque(objetivo: Node2D, es_cargada: bool) -> void:
	_soltar_bola() # si había otro ataque a medias, su bola sale ya
	_bola_pendiente = true
	_objetivo_pendiente = objetivo
	_cargada_pendiente = es_cargada
	if es_jugador and prefijo_input == "p1":
		voltear_hacia(get_global_mouse_position().x - global_position.x)
	# speed_scale (0.654) es para la idle: el ataque se compensa para durar lo que marca su línea de tiempo (1 s).
	var anim := "atacar_cargado" if es_cargada else "atacar"
	var rapidez := 1.0 / animaciones.speed_scale
	if not es_cargada:
		# Con Velocidad Ataque alta, la animación se acelera para caber entre dos ataques.
		rapidez *= maxf(1.0, animaciones.get_animation(anim).length / recarga_ataque_normal())
	animaciones.play(anim, -1, rapidez)
	animaciones.seek(0.0, true)

## Llamada desde la pista de método de "atacar" y "atacar_cargado".
func _soltar_bola() -> void:
	if not _bola_pendiente:
		return
	_bola_pendiente = false
	var objetivo := _objetivo_pendiente if is_instance_valid(_objetivo_pendiente) else null
	disparar_bola(objetivo, _cargada_pendiente)

func _al_terminar_animacion(anim: StringName) -> void:
	if anim == &"definitiva":
		if _curacion_pendiente:
			ejecutar_curacion()
		esta_atacando = false
	elif anim == &"atacar" or anim == &"atacar_cargado":
		_soltar_bola()
	else:
		return
	animaciones.play("idle")
	animaciones.seek(0.0, true)

func disparar_bola(objetivo: Node2D, es_cargada: bool) -> void:
	if not escena_bola_magica:
		print("Error: La escena de la bola mágica no ha sido asignada en el Inspector del Mago.")
		return
	
	var usar_raton := es_jugador and prefijo_input == "p1"
	var destino := get_global_mouse_position() if usar_raton else global_position
	if usar_raton:
		voltear_hacia(destino.x - global_position.x)

	var direccion := obtener_direccion_frente()
	var origen := to_global(Vector2(absf(punto_disparo.position.x) * direccion.x, punto_disparo.position.y))
	if usar_raton:
		objetivo = null
		if not origen.is_equal_approx(destino):
			direccion = origen.direction_to(destino)

	var escena := escena_bola_cargada if es_cargada and escena_bola_cargada else escena_bola_magica
	var nueva_bola = escena.instantiate()
	nueva_bola.lanzador = self
	get_tree().current_scene.add_child(nueva_bola)
	nueva_bola.global_position = origen
	nueva_bola.configurar_bola(objetivo, es_cargada, direccion, dano)
	var voz: AudioStreamPlayer2D = $"Cargado Sapo" if es_cargada else $"Hechizo Sapo"
	voz.play()
	if not es_cargada:
		nueva_bola.enemigo_golpeado.connect(acumular_energia.bind(carga_por_golpe), CONNECT_ONE_SHOT)
