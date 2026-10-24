extends CharacterBody2D

class_name CharacterBase

var Port: int
var Weight: String
var Accel: float
var AirAccel: float
var MaxSpeed: float
var FallSpeed: float
var FastFallSpeed: float
var ShortHopVelocity: float
var Traction: float
var JumpVelocity: float
var GravityMultiplier: float

var IsDashing: bool = false
var DashDirection: Vector2
var DashFrame: int = 0
var DashDuration: int
var IsDashingAir: bool


var facing_direction: int = 1
var crawling: bool
var crawlingSpeedModifier: float
var is_crouching: bool

var Gravity: float = float(
	ProjectSettings.get_setting("physics/2d/default_gravity")
)

@onready var animation_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _physics_process(delta: float) -> void:
	var input_frame := capture_local_input()
	simulate_frame(input_frame, delta)


func capture_local_input() -> InputFrame:
	var input_frame := InputFrame.new()

	input_frame.move_x = Input.get_axis("move_left", "move_right")
	input_frame.down = Input.is_action_pressed("down")
	input_frame.jump_pressed = Input.is_action_just_pressed("jump")
	input_frame.short_hop_pressed = Input.is_action_just_pressed("short_hop")
	input_frame.attack_pressed = Input.is_action_just_pressed("attack")
	input_frame.special_pressed = Input.is_action_just_pressed("special")
	input_frame.grab_pressed = Input.is_action_just_pressed("grab")
	input_frame.shield_held = Input.is_action_pressed("shield")
	input_frame.dash_pressed = Input.is_action_just_pressed("dash")
	return input_frame


func simulate_frame(input_frame: InputFrame, delta: float) -> void:
	handle_movement(input_frame, delta)
	handle_attacks(input_frame)
	update_animation()
	move_and_slide()

		
func handle_movement(input_frame: InputFrame, delta: float) -> void:
	var direction: float = input_frame.move_x
	var current_max_speed: float = MaxSpeed
	var current_accel: float = Accel if is_on_floor() else AirAccel

	if input_frame.dash_pressed and not IsDashing:
		if not is_on_floor():
			IsDashing = true
			IsDashingAir = true
			DashDirection = Input.get_vector("move_left", "move_right", "move_up","move_down")
		else:
			IsDashing = true
			IsDashingAir = false
			
	if IsDashing:
		if IsDashingAir:
			velocity = DashDirection * 100
			
		else:
			velocity.x
			
	# Agacharse: todos los personajes pueden hacerlo.
	is_crouching = is_on_floor() and input_frame.down

	# Movimiento lateral mientras se está agachado.
	if is_crouching:
		if crawling:
			current_max_speed *= crawlingSpeedModifier
			current_accel *= crawlingSpeedModifier
		else:
			direction = 0.0
			velocity.x = 0.0

	# Movimiento lateral normal.
	if direction != 0.0:
		velocity.x = move_toward(
			velocity.x,
			direction * current_max_speed,
			current_accel * delta
		)
	else:
		var friction: float = Traction if is_on_floor() else AirAccel * 0.25
		velocity.x = move_toward(
			velocity.x,
			0.0,
			friction * delta
		)

	# Salto corto y salto normal.
	if is_on_floor():
		if input_frame.short_hop_pressed:
			velocity.y = -ShortHopVelocity
		elif input_frame.jump_pressed:
			velocity.y = -JumpVelocity

	# Gravedad.
	if not is_on_floor():
		velocity.y += Gravity * GravityMultiplier * delta

	# Fast fall.
	if input_frame.down \
	and not is_on_floor() \
	and velocity.y >= 0.0:
		velocity.y = FastFallSpeed


func handle_attacks(input_frame: InputFrame) -> void:
	if input_frame.attack_pressed:
		print("Ataque normal solicitado")

	if input_frame.special_pressed:
		print("Ataque especial solicitado")

	if input_frame.grab_pressed:
		print("Agarre solicitado")
		
	if input_frame.shield_held:
		print("Escudito")


func update_animation() -> void:
	if is_on_floor():
		if absf(velocity.x) > 0.1:
			facing_direction = 1 if velocity.x > 0.0 else -1

	animation_sprite.flip_h = facing_direction == -1

	if not is_on_floor():
		if velocity.y < 0.0:
			animation_sprite.play("jump")
		else:
			animation_sprite.play("fall")
	elif absf(velocity.x) > 10.0:
		animation_sprite.play("run")
	else:
		animation_sprite.play("idle")
