
extends Node

signal client_connected
signal client_connection_failed
signal rollback_connected
signal rollback_connection_failed

var websocket_peer: WebSocketMultiplayerPeer
var rollback_peer: ENetMultiplayerPeer

var nickname: String = ""
var server_ip: String = ""
var port: int = 0
var is_host: bool = false

var rollback_started: bool = false
var rollback_peers: Array[int] = []


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.peer_connected.connect(_on_peer_connected)


# -------------------------
# WEBSOCKET: LOBBY
# -------------------------

func start_host(host_nickname: String, host_port: int) -> Error:
	websocket_peer = WebSocketMultiplayerPeer.new()

	var error := websocket_peer.create_server(host_port)
	if error != OK:
		websocket_peer = null
		return error

	is_host = true
	nickname = host_nickname
	port = host_port

	multiplayer.multiplayer_peer = websocket_peer
	return OK


func start_client(client_nickname: String, host_ip: String, host_port: int) -> Error:
	websocket_peer = WebSocketMultiplayerPeer.new()

	var url := "ws://%s:%d" % [host_ip, host_port]
	var error := websocket_peer.create_client(url)
	if error != OK:
		websocket_peer = null
		return error

	is_host = false
	nickname = client_nickname
	server_ip = host_ip
	port = host_port

	multiplayer.multiplayer_peer = websocket_peer
	return OK


func _on_connected_to_server() -> void:
	if multiplayer.multiplayer_peer == rollback_peer:
		_on_rollback_connected_to_server()
		return

	print("Conexión WebSocket establecida.")
	client_connected.emit()


func _on_connection_failed() -> void:
	if multiplayer.multiplayer_peer == rollback_peer:
		print("Falló la conexión ENet.")
		rollback_connection_failed.emit()
		return

	print("Falló la conexión WebSocket.")
	client_connection_failed.emit()


# -------------------------
# ENET: PARTIDA
# Acá arranca el lio del rollback
# hic sunt dracones diria yo
# here be dragons para el que no sepa latin
# aca hay dragones para el que no sepa ingles
# -------------------------

func _create_rollback_connection() -> Error:
	rollback_started = false
	rollback_peers.clear()

	# Dejamos de usar WebSocket antes de cambiar de transporte.
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

	if websocket_peer != null:
		websocket_peer.close()
		websocket_peer = null

	rollback_peer = ENetMultiplayerPeer.new()

	var error: Error

	if is_host:
		# Un cliente remoto + el host.
		error = rollback_peer.create_server(port, 1)
	else:
		error = rollback_peer.create_client(server_ip, port)
		while error != OK:
			await get_tree().create_timer(1).timeout
			error = rollback_peer.create_client(server_ip, port)

	if error != OK:
		rollback_peer = null
		print("Error al crear la conexión ENet: ", error)
		rollback_connection_failed.emit()
		return error

	multiplayer.multiplayer_peer = rollback_peer

	print("ENet inicializado. Host: ", is_host)
	return OK


func _on_peer_connected(peer_id: int) -> void:
	# Ignoramos las conexiones WebSocket del lobby.
	if rollback_peer == null:
		return
	if multiplayer.multiplayer_peer != rollback_peer:
		return
	if not is_host:
		return

	print("Cliente conectado por ENet: ", peer_id)

	_add_rollback_peer(peer_id)

	# El host inicia el rollback cuando ya tiene al cliente.
	if not rollback_started:
		rollback_started = true
		await get_tree().create_timer(2.0).timeout
		SyncManager.start()
		rollback_connected.emit()


func _on_rollback_connected_to_server() -> void:
	print("Conexión ENet establecida con el host.")

	# El servidor ENet tiene ID 1.
	_add_rollback_peer(1)

	rollback_connected.emit()


func _add_rollback_peer(peer_id: int) -> void:
	if rollback_peers.has(peer_id):
		return

	rollback_peers.append(peer_id)
	SyncManager.add_peer(peer_id)

	print("Peer registrado en SyncManager: ", peer_id)


# -------------------------
# CIERRE DE LA PARTIDA
# -------------------------

func _stop_rollback_connection() -> void:
	SyncManager.stop()
	SyncManager.clear_peers()

	rollback_started = false
	rollback_peers.clear()

	if rollback_peer != null:
		rollback_peer.close()
		rollback_peer = null

	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

	get_tree().reload_current_scene()
