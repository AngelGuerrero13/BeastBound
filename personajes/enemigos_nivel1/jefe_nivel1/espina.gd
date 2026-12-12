
extends Area2D

@export var velocidad: float = 180.0
@export var dano: int = 1
@export var tiempo_vida: float = 3.0

var direccion: Vector2 = Vector2.LEFT
var impacto: bool = false

@onready var animacion: AnimatedSprite2D = $"animaciones espinas"


func _ready() -> void:

	direccion = direccion.normalized()

	monitoring = true
	collision_layer = 0
	# Capa 1 (Mundo): se rompe contra las paredes. Capa 2 (Personaje): daña.
	collision_mask = 1 | 2
	animacion.play("vuelo espinas")
	animacion.rotation = direccion.angle() + PI

	if not body_entered.is_connected(_cuando_colisiona):
		body_entered.connect(_cuando_colisiona)

	if not area_entered.is_connected(_cuando_entra_area):
		area_entered.connect(_cuando_entra_area)

	# Conectar en vez de usar await: si la espina impacta antes, se libera
	# y la conexión desaparece con ella, sin errores.
	get_tree().create_timer(tiempo_vida).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:

	if impacto:
		return

	global_position += direccion * velocidad * delta


func _cuando_colisiona(cuerpo: Node2D) -> void:

	# Las paredes del nivel son StaticBody2D en la capa Mundo.
	if cuerpo is StaticBody2D or cuerpo is TileMapLayer:
		impacto = true
		queue_free()
		return

	aplicar_dano(cuerpo)


func _cuando_entra_area(area: Area2D) -> void:

	aplicar_dano(area)


func aplicar_dano(objetivo: Node) -> void:

	if impacto or is_queued_for_deletion():
		return

	var candidato: Node = objetivo

	while is_instance_valid(candidato):

		if candidato.is_in_group("Jugador"):

			print("JUGADOR ENCONTRADO: ", candidato.name)

			if candidato.has_method("recibir_dano"):

				impacto = true

				candidato.recibir_dano(dano)

				print("DAÑO APLICADO: ", dano)

				queue_free()
				return

			else:
				print("ERROR: No tiene recibir_dano")

			return

		candidato = candidato.get_parent()

	print("Impacto ignorado: no pertenece al jugador")
