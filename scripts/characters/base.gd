
extends SGCharacterBody2D
class_name CharacterBase

const ESCALA: int = 65536

# ==================================================
# STATE MACHINE
# ==================================================

var State: Attribs.StateEnum = Attribs.StateEnum.GROUNDED

var Ground: Attribs.GroundState = Attribs.GroundState.IDLE
var Air: Attribs.AirState = Attribs.AirState.JUMPING
var Dodge: Attribs.DodgeState = Attribs.DodgeState.DODGING
var Attack: Attribs.AttackState = Attribs.AttackState.NEUTRAL_GROUND


# ==================================================
# CHARACTER ATTRIBUTES
# ==================================================

var Weight: Attribs.WeightClass
var KnockBackMultiplier: int

var Accel: int
var AirAccel: int
var MaxSpeed: int
var FallSpeed: int
var FastFallSpeed: int
var ShortHopVelocity: int
var Traction: int
var JumpVelocity: int
var GravityMultiplier: int

var MaxAirJumps: int
var AirJumpsLeft: int

var IsFastFalling: bool = false


# ==================================================
# DODGE
# ==================================================

var IsDodging: bool = false
var IsDodgingAir: bool = false

var DodgeDirectionFloat: Vector2
var DodgeDirection: SGFixedVector2 = SGFixedVector2.new()

var DodgeFrame: int = 0
var DodgeDuration: int


# ==================================================
# MOVEMENT
# ==================================================

var facing_direction: int = 1

var crawling: bool
var crawlingSpeedModifier: int

var is_crouching: bool

var Gravity: int = (
	float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	* ESCALA
)


@onready var animation_sprite: AnimatedSprite2D = $AnimatedSprite2D


# ==================================================
# INITIALIZATION
# ==================================================

func set_weight(weight: Attribs.WeightClass) -> void:
	Weight = weight
	KnockBackMultiplier = Attribs.WEIGHT_MULTIPLIERS[Weight]


# ==================================================
# STATE TRANSITIONS
# ==================================================

func change_state(new_state: Attribs.StateEnum) -> void:

	if State == new_state:
		return

	State = new_state


func change_ground_state(new_state: Attribs.GroundState) -> void:

	change_state(Attribs.StateEnum.GROUNDED)
	Ground = new_state


func change_air_state(new_state: Attribs.AirState) -> void:

	change_state(Attribs.StateEnum.AIRBORNE)
	Air = new_state


func change_dodge_state(new_state: Attribs.DodgeState) -> void:

	change_state(Attribs.StateEnum.DODGE)
	Dodge = new_state


func change_attack_state(new_state: Attribs.AttackState) -> void:

	change_state(Attribs.StateEnum.ATTACK)
	Attack = new_state


# ==================================================
# ROLLBACK SERIALIZATION
# ==================================================

func _save_state() -> Dictionary:

	return {
		"State": State,

		"Ground": Ground,
		"Air": Air,
		"Dodge": Dodge,
		"Attack": Attack,

		"position": position,
		"velocity": velocity,

		"IsDodging": IsDodging,
		"IsDodgingAir": IsDodgingAir,

		"DodgeFrame": DodgeFrame,
		"DodgeDuration": DodgeDuration,

		"DodgeDirectionFloat": DodgeDirectionFloat,
		"DodgeDirection": DodgeDirection,

		"facing_direction": facing_direction,
		"is_crouching": is_crouching,

		"AirJumpsLeft": AirJumpsLeft,
		"IsFastFalling": IsFastFalling
	}


func _load_state(state: Dictionary) -> void:

	State = state["State"]

	Ground = state["Ground"]
	Air = state["Air"]
	Dodge = state["Dodge"]
	Attack = state["Attack"]

	position = state["position"]
	velocity = state["velocity"]

	IsDodging = state["IsDodging"]
	IsDodgingAir = state["IsDodgingAir"]

	DodgeFrame = state["DodgeFrame"]
	DodgeDuration = state["DodgeDuration"]

	DodgeDirectionFloat = state["DodgeDirectionFloat"]
	DodgeDirection = state["DodgeDirection"]

	facing_direction = state["facing_direction"]
	is_crouching = state["is_crouching"]

	AirJumpsLeft = state["AirJumpsLeft"]
	IsFastFalling = state["IsFastFalling"]


# ==================================================
# INPUT
# ==================================================

func _get_local_input() -> Dictionary:

	return {
		"direction": Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"down"
		),

		"down": Input.is_action_pressed("down"),

		"jump_pressed": Input.is_action_just_pressed("jump"),
		"short_hop_pressed": Input.is_action_just_pressed("short_hop"),

		"attack_pressed": Input.is_action_just_pressed("attack"),
		"special_pressed": Input.is_action_just_pressed("special"),
		"grab_pressed": Input.is_action_just_pressed("grab"),

		"shield_held": Input.is_action_pressed("shield"),
		"dash_pressed": Input.is_action_just_pressed("dash")
	}


func _network_process(input: Dictionary) -> void:
	simulate_frame(input)


# ==================================================
# SIMULATION
# ==================================================

func simulate_frame(input: Dictionary) -> void:
	handle_state(input)
	update_animation()
	move_and_slide()

	if input["down"]:
		print("state=", State, " floor=", is_on_floor(),
			" vx=", velocity.x / float(ESCALA),
			" vy=", velocity.y / float(ESCALA),
			" y=", fixed_position.y / float(ESCALA))
			
# ==================================================
# STATE MACHINE DISPATCHER
# ==================================================

func handle_state(input: Dictionary) -> void:
	match State:

		Attribs.StateEnum.GROUNDED:
			handle_grounded(input)

		Attribs.StateEnum.AIRBORNE:
			handle_airborne(input)

		Attribs.StateEnum.DODGE:
			handle_dodge(input)

		Attribs.StateEnum.ATTACK:
			handle_attack_state(input)

		Attribs.StateEnum.SHIELDING:
			handle_shield(input)

		Attribs.StateEnum.HITSTUN:
			handle_hitstun(input)

		Attribs.StateEnum.BLOCKSTUN:
			handle_blockstun(input)


# ==================================================
# FIXED POINT MOVEMENT
# ==================================================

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


# ==================================================
# GROUNDED STATE
# ==================================================

func handle_grounded(input: Dictionary) -> void:

	if not is_on_floor():
		if velocity.y >= 0:
			change_air_state(Attribs.AirState.FALLING)
		else:
			change_air_state(Attribs.AirState.JUMPING)
		return
	
	velocity.y = ESCALA 
	AirJumpsLeft = MaxAirJumps
	var current_max_speed: int = MaxSpeed
	var current_accel: int = Accel

	var direction := SGFixedVector2.new()
	direction.from_float(input["direction"])


	# --------------------------------------------------
	# DODGE
	# --------------------------------------------------

	if input["dash_pressed"]:
		start_dodge(input)
		return


	# --------------------------------------------------
	# SHIELD
	# --------------------------------------------------

	if input["shield_held"]:
		change_state(Attribs.StateEnum.SHIELDING)
		return


	# --------------------------------------------------
	# CROUCHING
	# --------------------------------------------------

	if input["down"]:
		change_ground_state(Attribs.GroundState.CROUCHING)
	elif Ground == Attribs.GroundState.CROUCHING:
		change_ground_state(Attribs.GroundState.IDLE)

	if Ground == Attribs.GroundState.CROUCHING:
		if crawling:
			current_max_speed = SGFixed.mul(
				current_max_speed,
				crawlingSpeedModifier 
			)

			current_accel = SGFixed.mul(
				current_accel,
				crawlingSpeedModifier 
			)
		else:
			direction.x = 0
			velocity.x = 0


	# --------------------------------------------------
	# HORIZONTAL MOVEMENT
	# --------------------------------------------------

	if direction.x != 0:
		var target_speed: int = SGFixed.mul(
			current_max_speed,
			direction.x
		)

		velocity.x = fixed_move_toward(
			velocity.x,
			target_speed,
			current_accel
		)
		change_ground_state(Attribs.GroundState.WALKING)

	else:
		velocity.x = fixed_move_toward(
			velocity.x,
			0,
			SGFixed.mul(Traction, 1024)
			)
		if Ground == Attribs.GroundState.WALKING:
			change_ground_state(Attribs.GroundState.DECELERATING)
		if Ground == Attribs.GroundState.DECELERATING && velocity.x == 0:
			change_ground_state(Attribs.GroundState.IDLE)
		

	# --------------------------------------------------
	# JUMP
	# --------------------------------------------------

	if input["short_hop_pressed"] or input["jump_pressed"]:
		IsFastFalling = false
		velocity.y = (
			-ShortHopVelocity
			if input["short_hop_pressed"]
			else -JumpVelocity
		)
		change_air_state(Attribs.AirState.JUMPING)

		return


	# --------------------------------------------------
	# ATTACK INPUT
	# --------------------------------------------------

	handle_attacks(input)


# ==================================================
# AIRBORNE STATE
# ==================================================

func handle_airborne(input: Dictionary) -> void:

	var direction := SGFixedVector2.new()
	direction.from_float(input["direction"])


	# --------------------------------------------------
	# LANDING
	# --------------------------------------------------

	if is_on_floor():
		AirJumpsLeft = MaxAirJumps
		IsFastFalling = false
		velocity.y = ESCALA # Necesito que el bicho de mierda se quede en el piso al caer
		change_ground_state(Attribs.GroundState.IDLE)
		return


	# --------------------------------------------------
	# DODGE
	# --------------------------------------------------

	if input["dash_pressed"]:

		start_dodge(input)
		return


	# --------------------------------------------------
	# HORIZONTAL MOVEMENT
	# --------------------------------------------------

	if direction.x != 0:

		var target_speed: int = SGFixed.mul(
			MaxSpeed,
			direction.x
		)

		velocity.x = fixed_move_toward(
			velocity.x,
			target_speed,
			AirAccel
		)

	else:

		var friction: int = SGFixed.mul(
			AirAccel,
			1024
		)

		velocity.x = fixed_move_toward(
			velocity.x,
			0,
			friction
		)


	# --------------------------------------------------
	# AIR JUMP
	# --------------------------------------------------

	if input["short_hop_pressed"] or input["jump_pressed"]:

		if AirJumpsLeft > 0:

			AirJumpsLeft -= 1
			IsFastFalling = false

			velocity.y = (
				-ShortHopVelocity
				if input["short_hop_pressed"]
				else -JumpVelocity
			)

			change_air_state(Attribs.AirState.JUMPING)

			return


	# --------------------------------------------------
	# FAST FALL
	# --------------------------------------------------

	if input["down"] and Air != Attribs.AirState.JUMPING:

		change_air_state(Attribs.AirState.FALLING)

		IsFastFalling = true
		velocity.y = FastFallSpeed


	# --------------------------------------------------
	# GRAVITY
	# --------------------------------------------------

	if not IsFastFalling:

		velocity.y += SGFixed.mul(
			Gravity,
			GravityMultiplier
		)

		if velocity.y >= 0:

			change_air_state(Attribs.AirState.FALLING)

			if velocity.y > FallSpeed:

				velocity.y = FallSpeed


	# --------------------------------------------------
	# ATTACK INPUT
	# --------------------------------------------------

	handle_attacks(input)


# ==================================================
# DODGE STATE
# ==================================================

func start_dodge(input: Dictionary) -> void:
	DodgeDirectionFloat = input["direction"]

	DodgeFrame = DodgeDuration

	IsDodging = true
	IsDodgingAir = not is_on_floor()


	# --------------------------------------------------
	# SELECT DODGE TYPE
	# --------------------------------------------------

	if DodgeDirectionFloat.x == 0.0 and is_on_floor():

		change_dodge_state(
			Attribs.DodgeState.SPOTDODGING
		)

	else:

		change_dodge_state(
			Attribs.DodgeState.DODGING
		)


	# --------------------------------------------------
	# DODGE DIRECTION
	# --------------------------------------------------

	if IsDodgingAir:

		DodgeDirectionFloat = DodgeDirectionFloat.normalized()

	else:

		DodgeDirectionFloat.y = 0

		DodgeDirectionFloat = DodgeDirectionFloat.normalized()


	DodgeDirection.from_float(DodgeDirectionFloat)


	# --------------------------------------------------
	# DODGE VELOCITY
	# --------------------------------------------------

	velocity = DodgeDirection.copy()
	velocity.imul(250)


func handle_dodge(_input: Dictionary) -> void:

	if DodgeFrame > 0:

		velocity = DodgeDirection.copy()
		velocity.imul(250)

		DodgeFrame -= 1

		return


	# --------------------------------------------------
	# DODGE END
	# --------------------------------------------------

	IsDodging = false

	if is_on_floor():

		if velocity.x == 0:

			change_ground_state(
				Attribs.GroundState.IDLE
			)

		else:

			change_ground_state(
				Attribs.GroundState.WALKING
			)

	else:

		if velocity.y >= 0:

			change_air_state(
				Attribs.AirState.FALLING
			)

		else:

			change_air_state(
				Attribs.AirState.JUMPING
			)


# ==================================================
# ATTACK STATE
# ==================================================

func handle_attack_state(_input: Dictionary) -> void:

	# TODO:
	# Startup frames
	# Active frames
	# Recovery frames
	# Hitboxes
	# Cancel windows
	# Landing lag

	pass


func handle_attacks(input: Dictionary) -> void:

	if input["attack_pressed"]:

		print("Ataque normal solicitado")

	if input["special_pressed"]:

		print("Ataque especial solicitado")

	if input["grab_pressed"]:

		print("Agarre solicitado")


# ==================================================
# SHIELD STATE
# ==================================================

func handle_shield(input: Dictionary) -> void:

	if not input["shield_held"]:

		if abs(velocity.x) > 0:

			change_ground_state(
				Attribs.GroundState.WALKING
			)

		else:

			change_ground_state(
				Attribs.GroundState.IDLE
			)


# ==================================================
# HITSTUN STATE
# ==================================================

func handle_hitstun(_input: Dictionary) -> void:

	# TODO:
	# Knockback
	# Hitstun duration
	# DI
	# Teching

	pass


# ==================================================
# BLOCKSTUN STATE
# ==================================================

func handle_blockstun(_input: Dictionary) -> void:

	# TODO:
	# Shield knockback
	# Blockstun duration
	# Shield pressure

	pass


# ==================================================
# ANIMATIONS
# ==================================================

func update_animation() -> void:

	if is_on_floor():

		if absf(velocity.x) > 0.1:

			facing_direction = (
				1 if velocity.x > 0.0 else -1
			)


	animation_sprite.flip_h = facing_direction == -1


	match State:


		# --------------------------------------------------
		# GROUNDED
		# --------------------------------------------------

		Attribs.StateEnum.GROUNDED:

			match Ground:

				Attribs.GroundState.IDLE:

					animation_sprite.play("idle")

				Attribs.GroundState.WALKING:

					animation_sprite.play("run")

				Attribs.GroundState.CROUCHING:

					animation_sprite.play("crouch")


		# --------------------------------------------------
		# AIRBORNE
		# --------------------------------------------------

		Attribs.StateEnum.AIRBORNE:

			match Air:

				Attribs.AirState.JUMPING:

					animation_sprite.play("jump")

				Attribs.AirState.FALLING:

					animation_sprite.play("fall")


		# --------------------------------------------------
		# DODGE
		# --------------------------------------------------

		Attribs.StateEnum.DODGE:

			match Dodge:

				Attribs.DodgeState.SPOTDODGING:

					animation_sprite.play("spotdodge")

				Attribs.DodgeState.DODGING:

					animation_sprite.play("dodge")


		# --------------------------------------------------
		# ATTACK
		# --------------------------------------------------

		Attribs.StateEnum.ATTACK:

			animation_sprite.play("attack")


		# --------------------------------------------------
		# SHIELD
		# --------------------------------------------------

		Attribs.StateEnum.SHIELDING:

			animation_sprite.play("shield")


		# --------------------------------------------------
		# HITSTUN
		# --------------------------------------------------

		Attribs.StateEnum.HITSTUN:

			animation_sprite.play("hitstun")


		# --------------------------------------------------
		# BLOCKSTUN
		# --------------------------------------------------

		Attribs.StateEnum.BLOCKSTUN:

			animation_sprite.play("blockstun")
