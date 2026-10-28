extends Node2D


func _ready() -> void:
	var error: Error = await NetworkManager._create_rollback_connection()
	# Esto NO funciona con mas de 2 jugadores, si tratan de hacer algo como un
	# 1v1v1 me suicido.
	# Atte. El codigo

	if error != OK:
		push_error("No se pudo iniciar la conexión de combate.")
