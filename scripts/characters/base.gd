extends CharacterBody2D

class_name CharacterBase
var Port: int
var Weight: String
var Accel: float
var AirAccel: float
var MaxSpeed: float
var FallSpeed: float
var Traction: float
var JumpVelocity: float
var GravityMultiplier: float
var facing_direction: int = 1
var Gravity: float = float(
	ProjectSettings.get_setting("physics/2d/default_gravity")
)

@onready var animation_sprite: AnimatedSprite2D = $AnimatedSprite2D

func _physics_process(delta: float) -> void:
	handle_movement(delta)
	update_animation()
	move_and_slide()
	
func handle_movement(delta: float):
	var direction := Input.get_axis("move_left", "move_right")
	# En esta parte manejo solo movimiento lateral, mas abajo aparece en Y
	var current_accel := Accel if is_on_floor() else AirAccel
	if direction != 0.0:
		velocity.x = move_toward(
			velocity.x,
			direction * MaxSpeed,
			current_accel * delta
		)
	else:
		# Frenado al soltar el movimiento.
		var friction := Accel if is_on_floor() else AirAccel * 0.25
		velocity.x = move_toward(
			velocity.x,
			0.0,
			friction * delta
		)

	# Gravedad.
	if not is_on_floor():
		velocity.y += Gravity * GravityMultiplier * delta

	# Salto.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = -JumpVelocity


func update_animation() -> void:
	if is_on_floor():
		if absf(velocity.x) > 0.1:
			facing_direction = 1 if velocity.x > 0.0 else -1

	animation_sprite.flip_h = facing_direction == -1 # Si mira a la izquierda, refleja el sprite

	if not is_on_floor():
		if velocity.y < 0.0:
			animation_sprite.play("jump")
		else:
			animation_sprite.play("fall")
	elif absf(velocity.x) > 10.0:
		animation_sprite.play("run")
	else:
		animation_sprite.play("idle")
