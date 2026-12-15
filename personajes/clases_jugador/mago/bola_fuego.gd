extends "res://personajes/proyectil_base.gd"

@export var velocidad_bola_fuego: float = 300.0
@export var velocidad_bola_fuego_cargada: float = 200.0
## Cuánto se agranda la bola en el ataque cargado (la bola cargada propia usa 1).
@export var escala_cargada: float = 3.0

var objetivo: Node2D = null
var es_ataque_cargado: bool = false

func _ready() -> void:
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if has_node("Animacion Fuego"):
		$"Animacion Fuego".play("default")

## dano_mago: el Dano del mago (inspector). El ataque cargado hace el doble.
func configurar_bola(nuevo_objetivo: Node2D, cargado: bool, direccion_base: Vector2, dano_mago: int = 1) -> void:
	objetivo = nuevo_objetivo
	es_ataque_cargado = cargado

	var dano_final = dano_mago * 2 if es_ataque_cargado else dano_mago
	velocidad = velocidad_bola_fuego_cargada if es_ataque_cargado else velocidad_bola_fuego
	scale = Vector2.ONE * escala_cargada if es_ataque_cargado else Vector2.ONE

	configurar(direccion_base, true, dano_final)

func configurar(dir: Vector2, es_de_jugador: bool, dano_modificado: int = -1) -> void:
	super(dir, es_de_jugador, dano_modificado)
	# Hacia la izquierda la bola gira media vuelta: su zona de impacto sigue hacia el suelo.
	var forma: CollisionShape2D = $"Colision Proyectil"
	forma.position.y = absf(forma.position.y) * (-1.0 if dir.x < 0.0 else 1.0)

func _physics_process(delta: float) -> void:
	if objetivo and is_instance_valid(objetivo):
		direccion_vuelo = (objetivo.global_position - global_position).normalized()
		rotation = direccion_vuelo.angle()
		
	super._physics_process(delta)
