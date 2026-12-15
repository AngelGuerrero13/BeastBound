extends Node2D

@export var color := Color("ff892b")
@export var radio := 30.0
var avance := 1.0

func iniciar() -> void:
	var pulso := create_tween()
	pulso.tween_method(_dibujar, 0.0, 1.0, 0.39)

func _dibujar(t: float) -> void:
	avance = t
	queue_redraw()

func _draw() -> void:
	if avance >= 1.0:
		return
	var t := avance
	var r := radio * (1.0 - pow(1.0 - t, 3.0))
	var brillo := Color("fff3b0").lerp(color, minf(1.0, t * 3.0))
	brillo.a = 1.0 - t
	# Anillo rasante y chispas con trayectorias de distinta altura.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.28))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, brillo, 3.0 - 2.0 * t)
	draw_set_transform(Vector2.ZERO)
	for i in 14:
		var rumbo := Vector2.from_angle(-PI * (i + 0.5) / 14.0)
		var punta := rumbo * r * (0.55 + (i * 7 % 11) * 0.052)
		punta.y += 13.0 * t * t
		draw_line(punta.round(), (punta - rumbo * (1.0 - t) * 9.0).round(), brillo, 2.0 if i % 3 else 3.0)
