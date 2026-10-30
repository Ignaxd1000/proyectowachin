extends CharacterBase

## Personaje de prueba para el proyecto.
## Usa los inputs y la simulación heredados de CharacterBase.

const TEST_WEIGHT: int = 1

func _ready() -> void:
	# Estado inicial
	State = Attribs.StateEnum.IDLE
	Weight = TEST_WEIGHT

	# El multiplicador debe calcularse después de asignar el peso.
	KnockBackMultiplier = Attribs.WEIGHT_MULTIPLIERS[Weight]

	# Estadísticas de prueba
	# Los valores de movimiento deben revisarse junto con las
	# unidades utilizadas por CharacterBase.
	Accel = 1000 * ESCALA
	AirAccel = 500 * ESCALA
	MaxSpeed = 5 * ESCALA
	FallSpeed = 10 * ESCALA
	FastFallSpeed = 15 * ESCALA
	ShortHopVelocity = 8 * ESCALA
	JumpVelocity = 12 * ESCALA
	Traction = 800
	GravityMultiplier = 1
	MaxAirJumps = 1
	AirJumpsLeft = MaxAirJumps
	# Esquiva
	DodgeDuration = 12
	IsDodging = false
	IsDodgingAir = false
	DodgeFrame = 0

	# Movimiento adicional
	crawling = true
	crawlingSpeedModifier = 1
	is_crouching = false

	facing_direction = 1

	print("TestCharacter inicializado")
