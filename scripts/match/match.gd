extends Node2D

@export var host_character_scene: PackedScene = preload("res://scenes/characters/TestCharacter.tscn")
@export var client_character_scene: PackedScene = preload("res://scenes/characters/TestCharacter.tscn")
@onready var players: Node2D = $Players 

const HOST_START: Vector2 = Vector2(400,300)
const CLIENT_START: Vector2 = Vector2(800, 300)
const SCENE_POST: Vector2 = Vector2(550,450)
const SCENE_X: Vector2 = Vector2(1,0)
const SCENE_Y: Vector2 = Vector2(0,2)
const PLAYER_SCALING: Vector2 = Vector2(0.25,0.25)
signal remote_match_ready
var _remote_ready := false

func _ready() -> void:
	var connection_signal := NetworkManager.rollback_connected
	var error: Error = await NetworkManager._create_rollback_connection()
	# Esto NO funciona con mas de 2 jugadores, si tratan de hacer algo como un
	# 1v1v1 me suicido.
	# Atte. El codigo
	
	if error != OK:
		push_error("No se pudo iniciar la conexión de combate.")
		return
		
	await connection_signal

	
	_create_players()
	if multiplayer.is_server():
		await remote_match_ready
		NetworkManager._start_rollback()
	else:
		rpc_id(1, "_mark_match_ready")
		
func _create_players() -> void:
	var host_char := host_character_scene.instantiate()
	var client_char := client_character_scene.instantiate()
	
	# Set names before entering the tree so rollback paths are identical on both peers.
	host_char.name = "HostChar"
	client_char.name = "ClientChar"
	players.add_child(host_char)
	players.add_child(client_char)

	var PLAYER_SCALE := SGFixedVector2.new()
	PLAYER_SCALE.from_float(PLAYER_SCALING)
	var host_fixed_position := SGFixedVector2.new()
	host_fixed_position.from_float(HOST_START)
	host_char.set_fixed_position(host_fixed_position)
	host_char.set_fixed_scale(PLAYER_SCALE)
	host_char.sync_to_physics_engine()

	var client_fixed_position := SGFixedVector2.new()
	client_fixed_position.from_float(CLIENT_START)
	client_char.set_fixed_position(client_fixed_position)
	client_char.set_fixed_scale(PLAYER_SCALE)
	client_char.sync_to_physics_engine()
	
	var scenery_fixed_position := SGFixedVector2.new()
	var scenery_fixed_Xscale := SGFixedVector2.new()
	var scenery_fixed_Yscale := SGFixedVector2.new()
	scenery_fixed_position.from_float(SCENE_POST)
	scenery_fixed_Xscale.from_float(SCENE_X) 
	scenery_fixed_Yscale .from_float(SCENE_Y)
	$SGStaticBody2D.set_global_fixed_position(scenery_fixed_position)
	$SGStaticBody2D.sync_to_physics_engine()
	
	host_char.set_multiplayer_authority(1)
	var client_peer_id := NetworkManager.rollback_peers[0] if multiplayer.is_server() else multiplayer.get_unique_id()
	client_char.set_multiplayer_authority(client_peer_id)
	
@rpc("any_peer", "call_remote", "reliable")
func _mark_match_ready() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != NetworkManager.rollback_peers[0] or _remote_ready:
		return
	_remote_ready = true
	remote_match_ready.emit()
	
