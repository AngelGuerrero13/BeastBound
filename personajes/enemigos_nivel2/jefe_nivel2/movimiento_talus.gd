extends AnimatedSprite2D

## Desplazamientos pequeños alrededor del apoyo. Nunca se mueve la colisión al respirar.
## Escala de las hojas antiguas (celdas de más de 300 px). Las nuevas, de 96 px,
## usan la escala del propio nodo.
@export var escala_hojas_grandes := 0.2

var base: Vector2
var escala_nodo: Vector2
var escala: Vector2
var tiempo := 0.0

func _ready() -> void:
	base = position
	escala_nodo = scale
	_elegir_escala()
	animation_changed.connect(_cambiar)


func _elegir_escala() -> void:
	var cuadro := sprite_frames.get_frame_texture(animation, 0)
	escala = Vector2.ONE * escala_hojas_grandes if cuadro.get_height() > 200 else escala_nodo


func _cambiar() -> void:
	tiempo = 0.0
	_elegir_escala()
	position = base
	scale = escala
	rotation = 0.0
	self_modulate = Color.WHITE
	queue_redraw()


func _process(delta: float) -> void:
	tiempo += delta
	var f := frame + frame_progress
	var lado := 1.0 if flip_h else -1.0
	var apoyo := 31.0
	var alto := 1.0
	var avance := 0.0
	var brillo := 0.0
	match animation:
		&"reposo_piedra":
			# Un solo dibujo mientras no haya hoja de reposo: respira un poco.
			alto = 1.0 + 0.012 * sin(tiempo * 2.6)
			apoyo = 36.0
		&"caminar":
			apoyo = 36.0
		&"ataque_piedra":
			# Los dibujos ya llevan el movimiento; aquí solo se enciende la lava.
			apoyo = 36.0
			brillo = 0.3 * smoothstep(0, 2.8, f) * (1.0 - smoothstep(3, 6, f))
		&"enterrado", &"despertar":
			# El montón está dibujado más arriba que los pies del gólem ya formado.
			apoyo = [30.75, 34.5, 36.0][clampi(frame - 14, 0, 2)] if animation == &"despertar" else 30.0
			if animation == &"despertar":
				avance = sin(tiempo * 40) * smoothstep(2, 6, f) * (1 - smoothstep(12, 15, f)) * 0.85
		&"caminar_lava", &"ataque_lava", &"lanzar_lava", &"aparicion_lava", &"reposo_lava", &"transformacion_lava", &"muerte":
			apoyo = 36.0
		_:
			apoyo = 30.0
	scale = escala * Vector2(1.0 - 0.52 * (alto - 1.0), alto)
	position = base + Vector2(lado * avance, 31.0 - apoyo * alto)
	self_modulate = Color(1.0 + brillo, 1.0 + brillo * 0.55, 1.0 + brillo * 0.22)
	if animation in [&"caminar", &"caminar_lava"]:
		queue_redraw()


func _draw() -> void:
	var f := frame + frame_progress
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / scale)
	if animation == &"caminar" or animation == &"caminar_lava":
		# En la hoja de piedra apoya un pie en el cuadro 0 y el otro en el 5.
		var tramo := f * 12.0 / 9.0 + 6.0 if animation == &"caminar" else f - 1.0
		var t := fposmod(tramo, 6.0) / 5.0
		var suelo := 35.0
		if t < 1:
			var x := 10.0 if fposmod(tramo, 12.0) < 6.0 else -10.0
			if flip_h:
				x = -x
			for i in 5:
				var polvo := Vector2(x + (i - 2) * (1.8 + 3 * t), suelo - (3 + i % 3) * t)
				draw_circle(polvo, 1 + 2 * t, Color(0.85, 0.57, 0.45, 0.5 * (1 - t)))
