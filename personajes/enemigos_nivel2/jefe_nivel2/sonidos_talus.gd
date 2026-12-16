extends Node2D

@onready var animacion: AnimatedSprite2D = $"../AnimacionTalus"
@onready var pasos: AudioStreamPlayer2D = $Pisadas
@onready var impulso: AudioStreamPlayer2D = $Impulso

const ANIMACIONES_ACTIVAS := [&"reposo_piedra", &"caminar", &"reposo_lava", &"caminar_lava"]

@onready var grunido_piedra: AudioStreamPlayer2D = $"Gruñido Piedra"
@onready var grunido_lava: AudioStreamPlayer2D = $"Gruñido Lava"

var azar_grunido := RandomNumberGenerator.new()
var espera_grunido := 0.0


func _ready() -> void:
	espera_grunido = azar_grunido.randf_range(3.0, 5.0)
	animacion.animation_changed.connect(_al_cambiar_animacion)
	animacion.frame_changed.connect(_al_dar_paso)


func _process(delta: float) -> void:
	if animacion.animation not in ANIMACIONES_ACTIVAS:
		return

	espera_grunido -= delta
	if espera_grunido > 0.0:
		return

	var lava := animacion.animation in [&"reposo_lava", &"caminar_lava"]
	var sonido := grunido_lava if lava else grunido_piedra
	sonido.pitch_scale = azar_grunido.randf_range(0.93, 1.07)
	sonido.play()
	espera_grunido = azar_grunido.randf_range(6.0, 10.0)


func _al_cambiar_animacion() -> void:
	# Un aturdimiento o cambio de fase puede interrumpir la preparación.
	impulso.stop()
	if animacion.animation not in ANIMACIONES_ACTIVAS:
		grunido_piedra.stop()
		grunido_lava.stop()
		espera_grunido = maxf(espera_grunido, 1.5)
	match animacion.animation:
		&"despertar":
			$Formacion.play()
		&"aparicion_lava":
			$Resurgir.play()
		&"ataque_piedra", &"ataque_lava", &"lanzar_lava":
			impulso.pitch_scale = 1.17 if animacion.animation == &"ataque_lava" else 1.0
			impulso.play()
		&"transformacion_lava":
			$Huida.play()
		&"muerte":
			$Derrumbe.play()


func _al_dar_paso() -> void:
	var lava := animacion.animation == &"caminar_lava"
	if not lava and animacion.animation != &"caminar":
		return
	# Los pies se apoyan en fotogramas distintos en las dos hojas de sprites.
	var contactos := [1, 7] if lava else [0, 5]
	if animacion.frame in contactos:
		pasos.pitch_scale = 0.91 if lava else 1.0
		pasos.play()


func recibir_golpe(es_nucleo: bool) -> void:
	# Un ataque múltiple no debe tapar el aviso del siguiente golpe.
	var sonido: AudioStreamPlayer2D = $Nucleo if es_nucleo else $Coraza
	if sonido.playing and sonido.get_playback_position() < 0.14:
		return
	sonido.pitch_scale = randf_range(0.93, 1.07)
	sonido.play()


func impacto(lava: bool) -> void:
	var sonido: AudioStreamPlayer2D = $"Impacto Lava" if lava else $Impacto
	sonido.pitch_scale = randf_range(0.96, 1.04)
	sonido.play()


func caida_magma() -> void:
	$Lluvia.play()
