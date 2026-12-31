extends Control

const MATCH_SCENE: PackedScene = preload("res://scenes/Match.tscn")

@onready var players_grid: GridContainer = $CanvasLayer/PanelContainer/HSplitContainer/RightPanel/PlayersGrid
@onready var start_button: Button = $CanvasLayer/PanelContainer/HSplitContainer/RightPanel/StartButton
@onready var chat_history: TextEdit = find_child("ChatHistory", true, false) as TextEdit
@onready var chat_input: LineEdit = find_child("ChatInput", true, false) as LineEdit


var player_labels: Dictionary = {}
var players: Dictionary = {}


func _ready() -> void:
	chat_history.editable = false
	chat_input.text_submitted.connect(_on_chat_input_submitted)
	
	players_grid.columns = 1

	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	start_button.pressed.connect(_on_start_pressed)

	if multiplayer.is_server():
		# El servidor siempre tiene el ID 1.
		players[1] = NetworkManager.nickname
		refresh_players()
		update_start_button()
	else:
		# El cliente informa su nickname al servidor.
		rpc_id(1, "register_player", NetworkManager.nickname)

	update_start_button()


@rpc("any_peer", "call_remote", "reliable")
func register_player(player_nickname: String) -> void:	# sirve para actualizar la lista de jugadores en el lobby y verificar su estado.
	if not multiplayer.is_server():
		return

	var peer_id := multiplayer.get_remote_sender_id()
	var clean_nickname := player_nickname.strip_edges()

	if clean_nickname.is_empty():
		return

	players[peer_id] = clean_nickname

	print("Jugador registrado: ", clean_nickname, " (ID ", peer_id, ")")

	refresh_players()
	update_start_button()

	# Envía la lista actualizada a todos los clientes.
	rpc("sync_players", make_player_list())


@rpc("authority", "call_remote", "reliable")
func sync_players(player_list: Array) -> void: 
	apply_player_list(player_list)


func make_player_list() -> Array:
	var player_list: Array = []

	for peer_id in players:	# meto los jugadores en un diccionario para enviarlos a los clientes, es mas facil de leer asi 
		player_list.append({
			"id": peer_id,
			"nickname": players[peer_id]
		})

	return player_list


func refresh_players() -> void:
	apply_player_list(make_player_list())


func apply_player_list(player_list: Array) -> void:
	for child in players_grid.get_children():
		child.queue_free()

	player_labels.clear()

	for player_data in player_list: #  Iteramos por el diccionario de jugadores y creamos un Label para cada uno, mostrando su nickname en el lobby.
		var peer_id: int = player_data["id"]
		var player_nickname: String = player_data["nickname"]

		var player_label := Label.new()
		player_label.text = player_nickname

		players_grid.add_child(player_label)
		player_labels[peer_id] = player_label

	update_start_button()


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return

	if not players.has(peer_id):
		return

	print("Jugador desconectado: ", players[peer_id])

	players.erase(peer_id)

	refresh_players()
	rpc("sync_players", make_player_list())


func update_start_button() -> void:
	start_button.disabled = not multiplayer.is_server() or players.size() < 2


func _on_start_pressed() -> void:
	if not multiplayer.is_server():
		return

	if players.size() < 2:
		return

	start_button.disabled = true
	rpc("start_match")
	await get_tree().create_timer(1.0).timeout # Esto es muy pero que muy estupido
	_enter_match()


@rpc("authority", "call_remote", "reliable")
func start_match() -> void:
	_enter_match()


func _enter_match() -> void:
	var error := get_tree().change_scene_to_packed(MATCH_SCENE)

	if error != OK:
		push_error("No se pudo cargar Match.tscn. Código: %s" % error)

func _on_chat_input_submitted(text: String) -> void:
	var clean_message := text.strip_edges()

	if clean_message.is_empty():
		return

	if clean_message.length() > 300:
		show_chat_message("Sistema", "El mensaje no puede superar los 300 caracteres.")  # despues de haber hecho el caso de prueba meti esto
		return

	chat_input.clear()

	if multiplayer.is_server():
		broadcast_chat_message(1, clean_message)
	else:
		rpc_id(1, "receive_chat_message", clean_message)


@rpc("any_peer", "call_remote", "reliable")
func receive_chat_message(message: String) -> void:  # muchos se confunden acá, pero hay que acordarse que estas funciones las llaman 
													 # los clientes remotamente para que se ejecuten en el servidor.
	if not multiplayer.is_server():
		return

	var sender_id := multiplayer.get_remote_sender_id()

	if not players.has(sender_id):
		return

	var clean_message := message.strip_edges()

	if clean_message.is_empty() or clean_message.length() > 300:
		return

	broadcast_chat_message(sender_id, clean_message)


func broadcast_chat_message(sender_id: int, message: String) -> void:
	if not multiplayer.is_server():
		return

	if not players.has(sender_id):
		return

	var sender_nickname: String = players[sender_id]

	# El host también debe ver el mensaje en su propio historial.
	show_chat_message(sender_nickname, message)

	# Los clientes reciben el mismo mensaje.
	rpc("display_chat_message", sender_nickname, message)


@rpc("authority", "call_remote", "reliable")
func display_chat_message(sender_nickname: String, message: String) -> void:
	show_chat_message(sender_nickname, message)


func show_chat_message(sender_nickname: String, message: String) -> void:
	chat_history.text += "[%s]: %s\n" % [sender_nickname, message]
	chat_history.scroll_vertical = int(chat_history.get_line_count())
