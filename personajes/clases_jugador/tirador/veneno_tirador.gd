extends Node2D

@export_range(1, 10) var pulsos: int = 6
@export_range(1, 10) var dano_por_pulso: int = 1
@export_range(0.1, 2.0) var intervalo: float = 0.60
@export_range(0.05, 1.0) var duracion_empuje: float = 0.24

@onready var marca: Node2D = $Marca
@onready var motas: CPUParticles2D = $Motas
@onready var _victima: Node2D = get_parent()
@onready var _cuerpo := get_parent() as CharacterBody2D

var _pendientes: int
var _hasta_pulso: float
var _direccion: Vector2
var _distancia_empuje: float
var _avance_empuje: float
var _desvanecimiento: float
var _animacion_marca: Tween
## Tirador que envenenó; cada pulso le cuenta como ataque suyo.
var lanzador: Node2D = null


func aplicar(direccion: Vector2, distancia: float) -> void:
	_pendientes = pulsos
	_hasta_pulso = intervalo
	_direccion = direccion
	_distancia_empuje = distancia if _victima.se_puede_empujar else 0.0
	_avance_empuje = 0.0
	_desvanecimiento = motas.lifetime
	motas.emitting = true
	_animar_marca(0.26)


func _physics_process(delta: float) -> void:
	if _victima.vida <= 0 or _victima.is_queued_for_deletion():
		queue_free()
		return

	if _pendientes == 0:
		_desvanecimiento -= delta
		if _desvanecimiento <= 0.0:
			queue_free()
		return

	_avanzar_empuje(delta)
	_hasta_pulso -= delta
	while _hasta_pulso <= 0.0 and _pendientes > 0:
		_hasta_pulso += intervalo
		_pendientes -= 1
		if is_instance_valid(lanzador) and _victima.has_method("registrar_atacante"):
			_victima.registrar_atacante(lanzador)
		_victima.recibir_dano(dano_por_pulso)
		_animar_marca(0.36)
		if _pendientes == 0 or _victima.vida <= 0:
			motas.emitting = false
			break


func _avanzar_empuje(delta: float) -> void:
	if _cuerpo == null or _avance_empuje >= 1.0:
		return
	var avance := minf(_avance_empuje + delta / duracion_empuje, 1.0)
	var restante := 1.0 - _avance_empuje
	var nuevo_restante := 1.0 - avance
	var paso := _distancia_empuje * (restante * restante - nuevo_restante * nuevo_restante)
	_avance_empuje = avance
	if _cuerpo.move_and_collide(_direccion * paso):
		_avance_empuje = 1.0


func _animar_marca(duracion: float) -> void:
	if _animacion_marca != null:
		_animacion_marca.kill()
	marca.scale = Vector2(0.55, 0.55)
	marca.modulate.a = 0.9
	_animacion_marca = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animacion_marca.tween_property(marca, "scale", Vector2(1.4, 1.4), duracion)
	_animacion_marca.tween_property(marca, "modulate:a", 0.0, duracion)
