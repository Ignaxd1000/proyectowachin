extends SGCharacterBody2D

class_name CharacterBase

var State: Attribs.StateEnum = Attribs.StateEnum.IDLE
var Port: int
var Weight: Attribs.WeightClass
var KnockBackMultiplier: float = Attribs.WEIGHT_MULTIPLIERS[Weight]
var Accel: float
var AirAccel: float
var MaxSpeed: float
var FallSpeed: float 
var FastFallSpeed: float 
var ShortHopVelocity: float 
var Traction: float 
var JumpVelocity: float
var GravityMultiplier: float 

var IsDodging: bool = false
var IsDodgingAir: bool
var DodgeDirectionFloat: Vector2
var DodgeDirection: SGFixedVector2 = SGFixedVector2.new()
var DodgeFrame: int = 0
var DodgeDuration: int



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
	print(direction)
	var current_max_speed: float = MaxSpeed
	var current_accel: float = Accel if is_on_floor() else AirAccel
	
	if State != Attribs.StateEnum.ATTACKING_AIR:
		if input_frame.dash_pressed and State not in\
		 [Attribs.StateEnum.SPOTDODGING, Attribs.StateEnum.DODGING]:
			DodgeDirectionFloat = Input.get_vector("move_left", "move_right", "move_up","move_down")
			DodgeFrame = DodgeDuration
			if direction == 0.0 and is_on_floor():
				State = Attribs.StateEnum.SPOTDODGING
			else:
				State = Attribs.StateEnum.DODGING
				
			if not is_on_floor():
				DodgeDirectionFloat = DodgeDirectionFloat.normalized()
				DodgeDirection.from_float(DodgeDirectionFloat)
			else:
				DodgeDirectionFloat.y = 0
				DodgeDirectionFloat = DodgeDirectionFloat.normalized()
				DodgeDirection.from_float(DodgeDirectionFloat)
				
			velocity = DodgeDirection.copy()
			velocity.imul(250 * 65536)
				
		if State in [Attribs.StateEnum.SPOTDODGING, Attribs.StateEnum.DODGING]:
			if DodgeFrame > 0:
				velocity = DodgeDirection.copy()
				velocity.imul(250 * 65536)
				DodgeFrame -= 1
				return
			else:
				if is_on_floor() and velocity.x == 0:
					State = Attribs.StateEnum.IDLE
				elif is_on_floor() and absi(velocity.x) > 0:
					State = Attribs.StateEnum.WALKING
				elif velocity.y >= 0:
					State = Attribs.StateEnum.FALLING
				elif velocity.y < 0:
					State = Attribs.StateEnum.JUMPING
				return # Habria que ver esto como resulta en el gameplay, 
					   # le suma un frame al dodge donde no se puede hacer na. 
		
	# Agacharse: todos los personajes pueden hacerlo.
	if is_on_floor() and input_frame.down and State not in \
	[Attribs.StateEnum.SPOTDODGING,Attribs.StateEnum.HITSTUN, Attribs.StateEnum.BLOCKSTUN,\
	Attribs.StateEnum.ATTACKING_GROUNDED]:
		State = Attribs.StateEnum.CROUCHING

	# Movimiento lateral mientras se está agachado.
	if State == Attribs.StateEnum.CROUCHING and crawling:
		current_max_speed *= crawlingSpeedModifier
		current_accel *= crawlingSpeedModifier
				
	if is_on_floor() and not input_frame.down and State not in \
	[Attribs.StateEnum.WALKING,Attribs.StateEnum.SPOTDODGING,Attribs.StateEnum.HITSTUN,\
	Attribs.StateEnum.BLOCKSTUN, Attribs.StateEnum.ATTACKING_GROUNDED]:
		State = Attribs.StateEnum.IDLE
	

	# Movimiento lateral normal.
	if direction != 0.0 and State not in \
	[Attribs.StateEnum.DODGING,Attribs.StateEnum.SPOTDODGING,Attribs.StateEnum.HITSTUN,\
	Attribs.StateEnum.BLOCKSTUN, Attribs.StateEnum.ATTACKING_GROUNDED]:
		
		
		if State == Attribs.StateEnum.CROUCHING and not crawling:
			direction = 0
			velocity.x = 0
	
		if is_on_floor():
			if State == Attribs.StateEnum.IDLE:
				State = Attribs.StateEnum.WALKING
			velocity.x = move_toward(
				velocity.x,
				direction * current_max_speed,
				current_accel * delta
			)
		else:
			velocity.x = move_toward(
				velocity.x,
				direction * current_max_speed,
				AirAccel * delta
			)
	elif State not in \
	[Attribs.StateEnum.DODGING,Attribs.StateEnum.SPOTDODGING,Attribs.StateEnum.HITSTUN,\
	Attribs.StateEnum.BLOCKSTUN, Attribs.StateEnum.ATTACKING_GROUNDED]:
		var friction: float = Traction if is_on_floor() else AirAccel * 0.25
		velocity.x = move_toward(
			velocity.x,
			0,
			friction * delta
		)
		
		# Salto corto y salto normal.
	if is_on_floor():
			
		if input_frame.short_hop_pressed:
			State = Attribs.StateEnum.JUMPING
			velocity.y = -ShortHopVelocity
		elif input_frame.jump_pressed:
			State = Attribs.StateEnum.JUMPING
			velocity.y = -JumpVelocity

	# Gravedad.
	if not is_on_floor() and State not in [Attribs.StateEnum.DODGING,Attribs.StateEnum.SPOTDODGING]:
		velocity.y += Gravity * GravityMultiplier * delta
		if velocity.y >= 0:
			State = Attribs.StateEnum.FALLING

	# Fast fall.
	if input_frame.down \
	and not is_on_floor() \
	and State not in [Attribs.StateEnum.DODGING,Attribs.StateEnum.SPOTDODGING, Attribs.StateEnum.JUMPING]:
		State = Attribs.StateEnum.FALLING
		velocity.y = FastFallSpeed


func handle_attacks(input_frame: InputFrame) -> void:
	if State not in []:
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
		if State == Attribs.StateEnum.JUMPING:
			animation_sprite.play("jump")
		else:
			animation_sprite.play("fall")
	elif absf(velocity.x) > 10.0:
		animation_sprite.play("run")
	else:
		animation_sprite.play("idle")
