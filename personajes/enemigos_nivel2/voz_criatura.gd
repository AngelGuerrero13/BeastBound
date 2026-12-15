extends AudioStreamPlayer2D

# Una sola llamada ambiental a la vez por grupo de enemigos.
var azar := RandomNumberGenerator.new()
var espera := 0.0
var anterior_sono := false

func _ready() -> void:
	add_to_group("Voces Volcan")
	espera = azar.randf_range(1.3, 3.9)

func _process(delta: float) -> void:
	espera -= delta
	if espera > 0.0 or get_parent().vida <= 0:
		return
	for voz in get_tree().get_nodes_in_group("Voces Volcan"):
		if voz.playing:
			espera = azar.randf_range(0.55, 1.45)
			return
	pitch_scale = azar.randf_range(0.86, 1.13)
	play()
	espera = azar.randf_range(4.0, 7.5)

func atacar(sonido: AudioStreamPlayer2D) -> void:
	anterior_sono = not anterior_sono and not playing and azar.randf() < 0.63
	if anterior_sono:
		sonido.pitch_scale = azar.randf_range(0.91, 1.12)
		sonido.play()
		espera = maxf(espera, 1.1)

func silenciar() -> void:
	set_process(false)
	stop()
