extends Node2D

## Arena del jefe: al derrotarlo se abre "ZonaSalida". Cuando todos los jugadores
## vivos la cruzan, se carga el siguiente nivel en segundo plano conservando sus
## estadísticas (ver el autoload Progreso).

## Jefe de la arena. Si se deja vacío, se usa el primer hijo con la señal "ha_muerto".
@export var jefe: Node
@export_file("*.tscn") var siguiente_nivel: String = "res://niveles/nivel 2/nivel_oleada_2.tscn"

## Desactívalo si tras esta pelea quedan más tramos del mismo nivel.
@export var completa_nivel := true

@onready var zona_salida: Area2D = get_node_or_null("ZonaSalida")
@onready var aviso_salida: Label = get_node_or_null("Interfaz Salida/Aviso Salida")

var jefe_derrotado := false
var cambiando := false


func _ready() -> void:
	if aviso_salida:
		aviso_salida.visible = false
	if zona_salida:
		zona_salida.set_deferred("monitoring", false)
		zona_salida.body_entered.connect(_al_entrar_salida)
	if jefe == null:
		for hijo in get_children():
			if hijo.has_signal("ha_muerto"):
				jefe = hijo
				break
	if jefe:
		jefe.ha_muerto.connect(_al_derrotar_jefe, CONNECT_ONE_SHOT)
	else:
		push_warning("GestorJefe: no hay jefe asignado en '%s'." % get_path())


func _al_derrotar_jefe() -> void:
	jefe_derrotado = true
	var nivel := get_parent()
	if completa_nivel:
		Progreso.completar_nivel(nivel.numero_nivel if "numero_nivel" in nivel else 1)
	if zona_salida == null:
		_ir_al_siguiente_nivel()
		return
	zona_salida.set_deferred("monitoring", true)
	if aviso_salida:
		aviso_salida.visible = true
	# Si ya había alguien parado en la salida, se comprueba al activarla.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_verificar_salida()


func _al_entrar_salida(cuerpo: Node2D) -> void:
	if jefe_derrotado and cuerpo.is_in_group("Jugador"):
		_verificar_salida()


func _verificar_salida() -> void:
	if cambiando or zona_salida == null:
		return
	var dentro := zona_salida.get_overlapping_bodies()
	var hay_vivo := false
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if not get_parent().is_ancestor_of(jugador) or jugador.is_queued_for_deletion():
			continue
		if not jugador.es_jugador or jugador.vida <= 0:
			continue
		hay_vivo = true
		if jugador not in dentro:
			return
	if hay_vivo:
		_ir_al_siguiente_nivel()


func _ir_al_siguiente_nivel() -> void:
	if cambiando:
		return
	# Si la raíz tiene Siguiente Tramo, se pasa a él con un fundido breve.
	var nivel := get_parent()
	if nivel.get("siguiente_tramo") is PackedScene:
		nivel.avanzar_al_siguiente()
		return
	cambiando = true
	if Progreso.cambiar_nivel(siguiente_nivel) != OK:
		cambiando = false
		push_error("GestorJefe: no se pudo cargar '%s'." % siguiente_nivel)
