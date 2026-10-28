extends Node2D

@export var host_character_scene: PackedScene = preload("res://scenes/characters/TestCharacter.tscn")
@export var client_character_scene: PackedScene = preload("res://scenes/characters/TestCharacter.tscn")
@onready var players: Node2D = $Players 

const HOST_START: Vector2i = Vector2i(400,300)
const CLIENT_START: Vector2i = Vector2i(800, 300)


func _ready() -> void:
	var connection_signal := NetworkManager.rollback_connected
	var error: Error = await NetworkManager._create_rollback_connection()
	# Esto NO funciona con mas de 2 jugadores, si tratan de hacer algo como un
	# 1v1v1 me suicido.
	# Atte. El codigo
	
	if error != OK:
		push_error("No se pudo iniciar la conexión de combate.")
		
	await connection_signal
	var host_char = host_character_scene.instantiate()
	var client_char = client_character_scene.instantiate()
	
	players.add_child(host_char)
	players.add_child(client_char)
	
	host_char.name = "HostChar"
	client_char.name = "ClientChar"
	host_char.position = HOST_START
	client_char.position = CLIENT_START
	
	host_char.set_multiplayer_authority(1)
	
	if multiplayer.is_server():
		client_char.set_multiplayer_authority(NetworkManager.rollback_peers[0])
	else:
		client_char.set_multiplayer_authority(multiplayer.get_unique_id())
		
	if multiplayer.is_server():	
		await get_tree().create_timer(2).timeout
		NetworkManager._start_rollback()
