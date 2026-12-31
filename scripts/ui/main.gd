extends Control

@onready var ip_input: LineEdit = $CanvasLayer/ConnPannel/GridContainer/HostField
@onready var port_input: LineEdit = $CanvasLayer/ConnPannel/GridContainer/PortField
@onready var nickname_input: LineEdit = $CanvasLayer/OptPannel/GridContainer/NickField
@onready var host_button: Button = $CanvasLayer/ConnPannel/GridContainer/ServerButton
@onready var client_button: Button = $CanvasLayer/ConnPannel/GridContainer/ClientButton
@onready var message: Label = $CanvasLayer/Message
const LOBBY_SCENE: PackedScene = preload("res://scenes/Lobby.tscn")

func _ready() -> void:
	host_button.pressed.connect(_on_host_pressed)
	client_button.pressed.connect(_on_client_pressed)

	NetworkManager.client_connected.connect(_on_client_connected)
	NetworkManager.client_connection_failed.connect(_on_client_connection_failed)


# --- Validaciones ---


func show_message(text: String) -> void:
	message.text = text


func validate_nickname() -> bool:
	var nickname := nickname_input.text.strip_edges()

	if nickname.is_empty():
		show_message("Debés ingresar un nickname.")
		nickname_input.grab_focus()
		return false

	return true


func validate_port() -> bool:
	var port_text := port_input.text.strip_edges()

	if not port_text.is_valid_int():
		show_message("El puerto debe ser un número entero.")
		port_input.grab_focus()
		return false

	var port := int(port_text)

	if port < 1 or port > 65535:
		show_message("El puerto debe estar entre 1 y 65535.")
		port_input.grab_focus()
		return false

	return true


func validate_ip() -> bool:
	var ip := ip_input.text.strip_edges()

	if ip.is_empty():
		show_message("Debés ingresar la IP del host.")
		ip_input.grab_focus()
		return false

	if not ip.is_valid_ip_address():
		show_message("La dirección IP no es válida.")
		ip_input.grab_focus()
		return false

	return true



# --- Botones ---

func _on_host_pressed() -> void:
	show_message("")

	if not validate_nickname():
		return

	if not validate_port():
		return

	var host_nickname := nickname_input.text.strip_edges()
	var host_port := int(port_input.text.strip_edges())

	var error = NetworkManager.start_host(host_nickname, host_port)

	if error != OK:
		show_message(
			"No se pudo iniciar el servidor. Código de error: %s" % error
		)
		return

	var scene_error := get_tree().change_scene_to_packed(LOBBY_SCENE)

	if scene_error != OK:
		show_message("El servidor inició, pero no se pudo abrir el lobby.")
		NetworkManager.websocket_peer.close()
		get_tree().get_multiplayer().multiplayer_peer = null


func _on_client_pressed() -> void:
	show_message("")

	if not validate_nickname():
		return

	if not validate_ip():
		return

	if not validate_port():
		return

	var nickname := nickname_input.text.strip_edges()
	var ip := ip_input.text.strip_edges()
	var port := int(port_input.text.strip_edges())

	var error := NetworkManager.start_client(nickname, ip, port)

	if error != OK:
		show_message("No se pudo iniciar la conexión. Código: %s" % error)
		return

	show_message("Conectando al servidor...")


func _on_client_connected() -> void:
	var scene_error := get_tree().change_scene_to_packed(LOBBY_SCENE)

	if scene_error != OK:
		show_message("Conectado, pero no se pudo abrir el lobby.")


func _on_client_connection_failed() -> void:
	show_message("No se pudo conectar. Revisá la IP, el puerto y el servidor.")
