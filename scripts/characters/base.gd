extends SGCharacterBody2D
class_name CharacterBase

const ESCALA: int = 65536

# Aviso que todo lo que diga int es un entero de PUNTO FIJO. Si le asignas 200 no se va a mover
# 200 pixeles, sino que se va a mover 200/65536 pixeles. Si queres que sea a mueva 200 pixeles
# tenes que multiplicar por ESCALA que es equivalente a 65536. La medida de pixeles me la saque
# del culo, pero sirve para demostrar eso.
 
var State: Attribs.StateEnum = Attribs.StateEnum.IDLE
var Weight: Attribs.WeightClass  # Definir
var KnockBackMultiplier: int = Attribs.WEIGHT_MULTIPLIERS[Weight]
var Accel: int  # Definir
var AirAccel: int  # Definir
var MaxSpeed: int  # Definir
var FallSpeed: int  # Definir
var FastFallSpeed: int  # Definir
var ShortHopVelocity: int  # Definir
var Traction: int  # Definir
var JumpVelocity: int  # Definir
var GravityMultiplier: int  # Definir
var MaxAirJumps: int  # Definir
var AirJumpsLeft: int  
var IsFastFalling: bool = false

var IsDodging: bool = false
var IsDodgingAir: bool
var DodgeDirectionFloat: Vector2
var DodgeDirection: SGFixedVector2 = SGFixedVector2.new()
var DodgeFrame: int = 0
var DodgeDuration: int  # Definir o estandarizar qsy



var facing_direction: int = 1
var crawling: bool  # Definir
var crawlingSpeedModifier: int  # Definir
var is_crouching: bool

var Gravity: int = ProjectSettings.get_setting("physics/2d/default_gravity") * ESCALA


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
		is_crouching = is_crouching,
		AirJumpsLeft = AirJumpsLeft,
		IsFastFalling = IsFastFalling
	}
	
func _load_state(state: Dictionary) -> void:
	print("Rollbackeadooo ", position)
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
	AirJumpsLeft = state["AirJumpsLeft"]
	IsFastFalling = state["IsFastFalling"]

	
func _get_local_input() -> Dictionary:
	var input := {}

	input["direction"] = Input.get_vector("move_left", "move_right", "move_up","down")
	input["down"] = Input.is_action_pressed("down")
	input["jump_pressed"] = Input.is_action_just_pressed("jump")
	input["short_hop_pressed"] = Input.is_action_just_pressed("short_hop")
	input["attack_pressed"] = Input.is_action_just_pressed("attack")
	input["special_pressed"] = Input.is_action_just_pressed("special")
	input["grab_pressed"] = Input.is_action_just_pressed("grab")
	input["shield_held"] = Input.is_action_pressed("shield")
	input["dash_pressed"] = Input.is_action_just_pressed("dash")

	return input

func _network_process(input: Dictionary) -> void:
	simulate_frame(input)


func simulate_frame(input: Dictionary) -> void:
	handle_movement(input)
	#handle_attacks(input)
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
	var current_max_speed: int = MaxSpeed
	var current_accel: int = Accel if is_on_floor() else AirAccel

	var direction: SGFixedVector2 = SGFixedVector2.new()
	direction.from_float(input["direction"])

	# --------------------------------------------------
	# DODGE
	# --------------------------------------------------

	if State not in [Attribs.StateEnum.ATTACKING_AIR, Attribs.StateEnum.BLOCKSTUN]:
		if input["dash_pressed"] and State not in [
			Attribs.StateEnum.DODGING,
			Attribs.StateEnum.SPOTDODGING
		]:
			DodgeDirectionFloat = input["direction"]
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
			velocity.imul(250)

		if State in [Attribs.StateEnum.DODGING, Attribs.StateEnum.SPOTDODGING]:
			if DodgeFrame > 0:
				velocity = DodgeDirection.copy()
				velocity.imul(250)
				DodgeFrame -= 1
				return
			else:
				if is_on_floor() and velocity.x == 0:
					State = Attribs.StateEnum.IDLE
				elif is_on_floor():
					State = Attribs.StateEnum.WALKING
				elif velocity.y >= 0:
					State = Attribs.StateEnum.FALLING
				else:
					State = Attribs.StateEnum.JUMPING

				return

	# --------------------------------------------------
	# BLOQUEO DE MOVIMIENTO
	# --------------------------------------------------

	if State in [
		Attribs.StateEnum.SPOTDODGING,
		Attribs.StateEnum.HITSTUN,
		Attribs.StateEnum.BLOCKSTUN,
		Attribs.StateEnum.DODGING,
		Attribs.StateEnum.ATTACKING_AIR,
		Attribs.StateEnum.ATTACKING_GROUNDED
	]:
		return

	# --------------------------------------------------
	# AGACHARSE
	# --------------------------------------------------

	if is_on_floor() and input["down"]:
		State = Attribs.StateEnum.CROUCHING
	elif is_on_floor() and State == Attribs.StateEnum.CROUCHING:
		State = Attribs.StateEnum.IDLE

	if State == Attribs.StateEnum.CROUCHING:
		if crawling:
			current_max_speed = SGFixed.mul(current_max_speed, crawlingSpeedModifier * ESCALA)
			current_accel = SGFixed.mul(current_accel, crawlingSpeedModifier * ESCALA)
		else:
			direction.x = 0
			velocity.x = 0

	# --------------------------------------------------
	# MOVIMIENTO HORIZONTAL
	# --------------------------------------------------

	if direction.x != 0:
		var target_speed: int = SGFixed.mul(current_max_speed, direction.x)

		velocity.x = fixed_move_toward(
			velocity.x,
			target_speed,
			current_accel
		)

		if is_on_floor() and State != Attribs.StateEnum.CROUCHING:
			State = Attribs.StateEnum.WALKING
	else:
		var friction: int = Traction if is_on_floor() else SGFixed.mul(AirAccel, 1024)

		velocity.x = fixed_move_toward(
			velocity.x,
			0,
			friction
		)

		if is_on_floor() and State == Attribs.StateEnum.WALKING:
			State = Attribs.StateEnum.IDLE

	# --------------------------------------------------
	# SALTO Y DOBLE SALTO
	# --------------------------------------------------

	if input["short_hop_pressed"] or input["jump_pressed"]:
		if is_on_floor() or AirJumpsLeft > 0:
			IsFastFalling = false
			if not is_on_floor():
				AirJumpsLeft -= 1

			velocity.y = (
				-ShortHopVelocity
				if input["short_hop_pressed"]
				else -JumpVelocity
			)

			State = Attribs.StateEnum.JUMPING

	# --------------------------------------------------
	# FAST FALL
	# --------------------------------------------------

	if input["down"] \
	and not is_on_floor() \
	and State != Attribs.StateEnum.JUMPING:
		State = Attribs.StateEnum.FALLING
		velocity.y = FastFallSpeed

	# --------------------------------------------------
	# RECARGA DE SALTOS AÉREOS
	# --------------------------------------------------

	if is_on_floor():
		AirJumpsLeft = MaxAirJumps
		IsFastFalling = false

	# --------------------------------------------------
	# GRAVEDAD
	# --------------------------------------------------

	if not is_on_floor() and not IsFastFalling:
		velocity.y += SGFixed.mul(Gravity, GravityMultiplier)

		if velocity.y >= 0:
			State = Attribs.StateEnum.FALLING

			if velocity.y > FallSpeed:
				velocity.y = FallSpeed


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
