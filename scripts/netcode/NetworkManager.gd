extends Node

signal client_connected
signal client_connection_failed

var websocket_peer: WebSocketMultiplayerPeer
var nickname: String = ""
var port: int = 0


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)


func start_host(host_nickname: String, host_port: int) -> Error:
	websocket_peer = WebSocketMultiplayerPeer.new()

	var error := websocket_peer.create_server(host_port)

	if error != OK:
		websocket_peer = null
		return error

	nickname = host_nickname
	port = host_port

	get_tree().get_multiplayer().multiplayer_peer = websocket_peer

	return OK


func start_client(client_nickname: String, host_ip: String, host_port: int) -> Error:
	websocket_peer = WebSocketMultiplayerPeer.new()

	var url := "ws://%s:%d" % [host_ip, host_port]
	var error := websocket_peer.create_client(url)

	if error != OK:
		websocket_peer = null
		return error

	nickname = client_nickname
	port = host_port

	get_tree().get_multiplayer().multiplayer_peer = websocket_peer

	return OK


func _on_connected_to_server() -> void:
	print("Conexión WebSocket establecida.")
	client_connected.emit()


func _on_connection_failed() -> void:
	print("Falló la conexión WebSocket.")
	websocket_peer = null
	client_connection_failed.emit()
