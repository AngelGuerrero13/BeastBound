extends "res://personajes/enemigoBasico/enemigo_basico.gd"

const ESTALLIDO := preload("res://personajes/enemigos_nivel1/hongo_explosivo/estallido_explosivo.tscn")
const DURACION_MECHA := 1.5

@export_range(0.1, 6.0, 0.05, "or_greater") var tiempo_detonacion: float = 1.5
@export var dano_explosion: int = 5

@onready var area_explosion: Area2D = $AreaExplosion
@onready var animaciones: AnimationPlayer = $"Animaciones Personaje"
@onready var voz: AudioStreamPlayer2D = $"Voz Explosivo"
@onready var mecha: AudioStreamPlayer2D = $"Sonido Mecha"

var detonando := false
var estallo := false
var tenia_objetivo := false


func _physics_process(delta: float) -> void:
	var mirada_anterior := sprite.flip_h
	super(delta)
	if vida <= 0:
		return

	var tiene_objetivo := is_instance_valid(jugador_objetivo)
	if tiene_objetivo and not tenia_objetivo and habilidad_disponible("voz_explosivo"):
		voz.pitch_scale = randf_range(0.95, 1.08)
		voz.play()
		aplicar_cooldown("voz_explosivo", 2.0)
	tenia_objetivo = tiene_objetivo

	if detonando:
		return
	var marcha := get_real_velocity()
	if absf(marcha.x) > 1.0:
		voltear_hacia(marcha.x)
	else:
		sprite.flip_h = mirada_anterior
		actualizar_offset_horizontal()
	animaciones.play("caminar" if marcha.length_squared() > 4.0 else "reposo")


func iniciar_ataque(ataque: String) -> void:
	if ataque != "ataque_normal" or detonando or vida <= 0:
		return
	detonando = true
	esta_atacando = true
	velocity = Vector2.ZERO
	var duracion := maxf(tiempo_detonacion, 0.1)
	var ritmo := DURACION_MECHA / duracion
	animaciones.play("mecha", -1.0, ritmo)
	mecha.pitch_scale = ritmo
	mecha.play()
	await get_tree().create_timer(duracion, false).timeout
	if vida > 0 and not is_queued_for_deletion():
		explotar()


func explotar() -> void:
	if estallo:
		return
	estallo = true
	var efecto := ESTALLIDO.instantiate() as Node2D
	var nivel := get_parent() as Node2D
	efecto.position = nivel.to_local(_pies()) if nivel else _pies()
	get_parent().add_child(efecto)

	for cuerpo in area_explosion.get_overlapping_bodies():
		if cuerpo != self and cuerpo.is_in_group("Jugador") and cuerpo.has_method("recibir_dano"):
			cuerpo.recibir_dano(dano_explosion)
	morir()
