extends SGCharacterBody2D
class_name CharacterBase

const ESCALA: int = 65536

# Aviso que todo lo que diga int es un entero de PUNTO FIJO. Si le asignas 200 no se va a mover
# 200 pixeles, sino que se va a mover 200/65536 pixeles. Si queres que sea a mueva 200 pixeles
# tenes que multiplicar por ESCALA que es equivalente a 65536. La medida de pixeles me la saque
# del culo, pero sirve para demostrar eso.
 
var State: Attribs.StateEnum = Attribs.StateEnum.IDLE
var Weight: Attribs.WeightClass
var KnockBackMultiplier: int = Attribs.WEIGHT_MULTIPLIERS[Weight]
var Accel: int
var AirAccel: int
var MaxSpeed: int
var FallSpeed: int
var FastFallSpeed: int
var ShortHopVelocity: int
var Traction: int
var JumpVelocity: int
var GravityMultiplier: int

var IsDodging: bool = false
var IsDodgingAir: bool
var DodgeDirectionFloat: Vector2
var DodgeDirection: SGFixedVector2 = SGFixedVector2.new()
var DodgeFrame: int = 0
var DodgeDuration: int



var facing_direction: int = 1
var crawling: bool
var crawlingSpeedModifier: int
var is_crouching: bool

var Gravity: int = float(ProjectSettings.get_setting("physics/2d/default_gravity")) * ESCALA


@onready var animation_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _save_state() -> Dictionary:
	return {
		State = State,
		position = position,
		IsDodging = IsDodging,
		IsDodgingAir = IsDodgingAir,
		DodgeFrame = DodgeFrame,
		DodgeDuration = DodgeDuration,
		DodgeDirectionFloat = DodgeDirectionFloat,
		DodgeDirection = DodgeDirection,
		velocity = velocity,
		facing_direction = facing_direction,
		is_crouching = is_crouching
	}
	
func _load_state(state: Dictionary) -> void:
	State = state["State"]
	position = state["position"]
	IsDodging = state["IsDodging"]
	IsDodgingAir = state["IsDodgingAir"]
	DodgeFrame = state["DodgeFrame"]
	DodgeDuration = state["DodgeDuration"]
	DodgeDirectionFloat = state["DodgeDirectionFloat"]
	DodgeDirection = state["DodgeDirection"]
	velocity = state["velocity"]
	facing_direction = state["facing_direction"]
	is_crouching = state["is_crouching"]

	
func _get_local_input() -> Dictionary:
	var input_dict := {}

	input_dict["direction"] = Input.get_vector("move_left", "move_right", "move_up","move_down")
	input_dict["down"] = Input.is_action_pressed("down")
	input_dict["jump_pressed"] = Input.is_action_just_pressed("jump")
	input_dict["short_hop_pressed"] = Input.is_action_just_pressed("short_hop")
	input_dict["attack_pressed"] = Input.is_action_just_pressed("attack")
	input_dict["special_pressed"] = Input.is_action_just_pressed("special")
	input_dict["grab_pressed"] = Input.is_action_just_pressed("grab")
	input_dict["shield_held"] = Input.is_action_pressed("shield")
	input_dict["dash_pressed"] = Input.is_action_just_pressed("dash")

	return input_dict

func _network_process(input: Dictionary) -> void:
	simulate_frame(input)


func simulate_frame(input: Dictionary) -> void:
	handle_movement(input)
	handle_attacks(input)
	update_animation()
	move_and_slide()

func fixed_move_toward(
	current: int,
	target: int,
	max_delta: int
) -> int:
	if absi(target - current) <= max_delta:
		return target

	if current < target:
		return current + max_delta

	return current - max_delta
		
func handle_movement(input: Dictionary) -> void:
	var current_max_speed: float = MaxSpeed
	var current_accel: float = Accel if is_on_floor() else AirAccel
	var direction: SGFixedVector2 = SGFixedVector2.new()
	direction.from_float(input["direction"])
	

	if State not in [Attribs.StateEnum.ATTACKING_AIR, Attribs.StateEnum.BLOCKSTUN]:
		if input["dash_pressed"] and State not in\
		 [Attribs.StateEnum.DODGING, Attribs.StateEnum.SPOTDODGING]:
			DodgeDirectionFloat = (input["direction"])
			DodgeFrame = DodgeDuration
			if DodgeDirectionFloat.x == 0.0 and is_on_floor():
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
				
		if State in [Attribs.StateEnum.DODGING, Attribs.StateEnum.SPOTDODGING]:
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
		
	if State not in [Attribs.StateEnum.SPOTDODGING, Attribs.StateEnum.HITSTUN, \
	Attribs.StateEnum.BLOCKSTUN, Attribs.StateEnum.DODGING, Attribs.StateEnum.ATTACKING_AIR, Attribs.StateEnum.ATTACKING_GROUNDED]:

		# Agacharse: todos los personajes pueden hacerlo.
		if is_on_floor() and input["down"]:
			State = Attribs.StateEnum.CROUCHING

		# Movimiento lateral mientras se está agachado.
		if State == Attribs.StateEnum.CROUCHING and crawling:
			current_max_speed *= crawlingSpeedModifier
			current_accel *= crawlingSpeedModifier
					
		if is_on_floor() and not input["down"] and State not in \
		[Attribs.StateEnum.WALKING]:
			State = Attribs.StateEnum.IDLE
		

		# Movimiento lateral normal.
		if direction.x != 0:
			
			if State == Attribs.StateEnum.CROUCHING and not crawling:
				direction.x = 0
				direction.y = 0
				velocity.x = 0
		
			if is_on_floor():
				if State == Attribs.StateEnum.IDLE:
					State = Attribs.StateEnum.WALKING
					velocity.x = fixed_move_toward(
						velocity.x,
						MaxSpeed * ESCALA,
						Accel
					)
			else:
				velocity.x = fixed_move_toward(
						velocity.x,
						MaxSpeed,
						AirAccel
					)
		else:
			var friction: int = (Traction if is_on_floor() else AirAccel * 0.25) * ESCALA
			velocity.x = fixed_move_toward(
				velocity.x,
				0,
				friction
			)
			
			# Salto corto y salto normal.
		if is_on_floor():
				
			if input.short_hop_pressed:
				State = Attribs.StateEnum.JUMPING
				velocity.y = -ShortHopVelocity
			elif input.jump_pressed:
				State = Attribs.StateEnum.JUMPING
				velocity.y = -JumpVelocity

		# Fast fall.
		if input["down"] \
		and not is_on_floor() \
		and State not in [Attribs.StateEnum.DODGING, Attribs.StateEnum.JUMPING]:
			State = Attribs.StateEnum.FALLING
			velocity.y = FastFallSpeed
	
	# Gravedad.
	if not is_on_floor() and State not in [Attribs.StateEnum.DODGING,Attribs.StateEnum.SPOTDODGING]:
		velocity.y += Gravity * GravityMultiplier
		if velocity.y >= 0:
			State = Attribs.StateEnum.FALLING


func handle_attacks(input: Dictionary) -> void:
	if State not in []:
		if input.attack_pressed:
			print("Ataque normal solicitado")

		if input.special_pressed:
			print("Ataque especial solicitado")

		if input.grab_pressed:
			print("Agarre solicitado")
			
		if input.shield_held:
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
