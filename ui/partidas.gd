extends Node

const MAX_PARTIDAS := 3
const TUTORIAL := "res://niveles/tutorial/tutorial.tscn"
## Escena de cada número de nivel; la usa una partida nueva y las guardadas antes de quitar Mundo.
const ESCENAS_NIVEL := {
	1: "res://niveles/nivel 1/nivel_oleda_1.tscn",
	2: "res://niveles/nivel 2/arena_talus_piedra.tscn",
}
## Las partidas antiguas guardaban esta escena contenedora, que ya no existe.
const MUNDO_ANTIGUO := "res://niveles/mundo.tscn"
const CARPETA := "user://partidas"

var espacio_activo := 0
var estado_pendiente: Dictionary = {}


func existe(espacio: int) -> bool:
	return espacio >= 1 and espacio <= MAX_PARTIDAS and FileAccess.file_exists(_ruta(espacio))


func leer(espacio: int) -> Dictionary:
	if not existe(espacio):
		return {}
	var archivo := ConfigFile.new()
	if archivo.load(_ruta(espacio)) != OK:
		return {}
	if archivo.get_value("partida", "version", 0) != 1:
		return {}
	var escena: Variant = archivo.get_value("partida", "escena", "")
	var jugadores: Variant = archivo.get_value("partida", "jugadores", null)
	var fecha: Variant = archivo.get_value("partida", "fecha", null)
	var nivel: Variant = archivo.get_value("partida", "nivel", 1)
	if not escena is String or not jugadores is Array or not fecha is String or not nivel is int:
		return {}
	if escena == MUNDO_ANTIGUO:
		# Partida guardada con Mundo: se conserva el nivel; las posiciones usaban rutas de Mundo.
		escena = ESCENAS_NIVEL.get(nivel, ESCENAS_NIVEL[1])
		jugadores = []
	elif not ResourceLoader.exists(escena):
		return {}
	for jugador in jugadores:
		if not jugador is Dictionary:
			return {}
		if not jugador.get("prefijo") is String or not jugador.get("posicion") is Vector2 or not jugador.get("vida") is int:
			return {}
		if not jugador.posicion.is_finite() or jugador.vida <= 0:
			return {}
	var nombre: Variant = archivo.get_value("partida", "nombre", "Equipo %d" % espacio)
	var avance: Variant = archivo.get_value("partida", "avance", 0)
	var tutorial_pendiente: Variant = archivo.get_value("partida", "tutorial_pendiente", false)
	if not nombre is String or nombre.strip_edges().is_empty() or nombre.length() > 24:
		return {}
	if not nivel is int or nivel < 1 or not avance is int or avance < 0 or avance > 100:
		return {}
	if not tutorial_pendiente is bool:
		return {}
	return {"jugadores": jugadores, "fecha": fecha, "nombre": nombre, "nivel": nivel, "avance": avance, "tutorial_pendiente": tutorial_pendiente, "escena": escena}


func crear(espacio: int, nombre: String = "") -> Error:
	if espacio < 1 or espacio > MAX_PARTIDAS:
		return ERR_INVALID_PARAMETER
	if existe(espacio):
		return ERR_ALREADY_EXISTS
	nombre = nombre.strip_edges()
	if nombre.is_empty() or nombre.length() > 24:
		return ERR_INVALID_PARAMETER
	return _escribir(espacio, [], nombre, 1, 0, true, ESCENAS_NIVEL[1])


## Activa la partida. No cambia de escena: después se eligen personajes y nivel en el mapa.
## Al entrar al nivel guardado, los jugadores recuperan su vida y su posición.
func abrir(espacio: int) -> Error:
	var datos := leer(espacio)
	if datos.is_empty():
		return ERR_FILE_CORRUPT
	# Consumir la primera entrada: el tutorial solo se marca pendiente en partidas nuevas.
	if datos.tutorial_pendiente:
		var guardado := _escribir(espacio, datos.jugadores, datos.nombre, datos.nivel, datos.avance, false, datos.escena)
		if guardado != OK:
			return guardado
	espacio_activo = espacio
	estado_pendiente = datos
	return OK


func eliminar(espacio: int) -> Error:
	if espacio < 1 or espacio > MAX_PARTIDAS:
		return ERR_INVALID_PARAMETER
	if not existe(espacio):
		return ERR_DOES_NOT_EXIST
	var resultado := DirAccess.remove_absolute(_ruta(espacio))
	if resultado == OK and espacio_activo == espacio:
		espacio_activo = 0
		estado_pendiente = {}
	return resultado


func guardar_actual() -> Error:
	var nivel := get_tree().current_scene
	if espacio_activo < 1 or espacio_activo > MAX_PARTIDAS or nivel == null:
		return ERR_UNCONFIGURED
	var anterior := leer(espacio_activo)
	if anterior.is_empty():
		return ERR_FILE_CORRUPT
	if nivel.scene_file_path == TUTORIAL:
		# Las posiciones del granero no pertenecen al Nivel 1.
		return _escribir(espacio_activo, [], anterior.nombre, 1, 0, false, ESCENAS_NIVEL[1])
	if not "numero_nivel" in nivel:
		return ERR_UNCONFIGURED
	var jugadores: Array = []
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if not nivel.is_ancestor_of(jugador) or not jugador.es_jugador or jugador.is_queued_for_deletion():
			continue
		if jugador.vida <= 0:
			return ERR_UNAVAILABLE
		jugadores.append({"prefijo": jugador.prefijo_input, "posicion": jugador.global_position, "vida": jugador.vida})
	if jugadores.is_empty():
		return ERR_UNAVAILABLE
	var avance: int = anterior.avance if anterior.nivel == nivel.numero_nivel else 0
	# shortcut: avance por distancia recorrida; sustituir cuando haya objetivos de nivel.
	if nivel.has_meta("inicio_avance") and "camara" in nivel:
		var inicio: float = nivel.get_meta("inicio_avance")
		for jugador in jugadores:
			var recorrido: float = inverse_lerp(inicio, float(nivel.camara.limit_right), jugador.posicion.x)
			avance = maxi(avance, clampi(floori(recorrido * 100.0), 0, 100))
	return _escribir(espacio_activo, jugadores, anterior.nombre, nivel.numero_nivel, avance, false, nivel.scene_file_path)


## Lo llama PuntosSpawn al crear cada personaje: si se está entrando al nivel guardado,
## el jugador recupera la vida y la posición de la partida.
func aplicar_a(jugador: Node, nivel: Node) -> void:
	if estado_pendiente.get("escena", "") != nivel.scene_file_path:
		return
	for datos in estado_pendiente.get("jugadores", []):
		if datos.prefijo == jugador.get("prefijo_input"):
			jugador.global_position = datos.posicion
			jugador.vida = clampi(datos.vida, 1, jugador.vida_maxima)


## La partida guardada ya se aplicó a este nivel: no volver a aplicarla.
func estado_aplicado(nivel: Node) -> void:
	if estado_pendiente.get("escena", "") == nivel.scene_file_path:
		estado_pendiente = {}


func _ruta(espacio: int) -> String:
	return "%s/partida_%d.cfg" % [CARPETA, espacio]


func _escribir(espacio: int, jugadores: Array, nombre: String, nivel: int, avance: int, tutorial_pendiente: bool = false, escena: String = "") -> Error:
	if escena.is_empty():
		escena = ESCENAS_NIVEL.get(nivel, ESCENAS_NIVEL[1])
	var resultado := DirAccess.make_dir_recursive_absolute(CARPETA)
	if resultado != OK:
		return resultado
	var archivo := ConfigFile.new()
	archivo.set_value("partida", "version", 1)
	archivo.set_value("partida", "escena", escena)
	archivo.set_value("partida", "fecha", Time.get_datetime_string_from_system(false, true))
	archivo.set_value("partida", "jugadores", jugadores)
	archivo.set_value("partida", "nombre", nombre)
	archivo.set_value("partida", "nivel", nivel)
	archivo.set_value("partida", "avance", avance)
	archivo.set_value("partida", "tutorial_pendiente", tutorial_pendiente)
	# Escribir primero el temporal evita truncar el guardado anterior si falla la escritura.
	var temporal := _ruta(espacio) + ".tmp"
	resultado = archivo.save(temporal)
	if resultado != OK:
		return resultado
	return DirAccess.rename_absolute(temporal, _ruta(espacio))
