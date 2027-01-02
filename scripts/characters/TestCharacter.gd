extends CharacterBase

## Personaje de prueba para el proyecto.
## Usa los inputs y la simulación heredados de CharacterBase.
## Todos los valores de movimiento están en punto fijo (px por frame a 60 FPS).


func _ready() -> void:
	# Estado inicial: si aparece en el aire, CharacterBase lo pasa a AIRBORNE.
	State = Attribs.StateEnum.GROUNDED
	Ground = Attribs.GroundState.IDLE

	set_weight(Attribs.WeightClass.MEDIUM)

	# Movimiento horizontal
	MaxSpeed = 2 * ESCALA
	Accel = 0.5 * ESCALA         # llega al máximo en 10 frames
	AirAccel = 2 * ESCALA
	Traction = 400 * ESCALA       # frena en 15 frames

	GravityMultiplier = 1  
	FallSpeed = 0.7 * ESCALA
	FastFallSpeed = 2  * ESCALA
	ShortHopVelocity = 1.2 * ESCALA
	JumpVelocity = 1 * ESCALA
	MaxAirJumps = 2
	AirJumpsLeft = MaxAirJumps

	# Esquiva
	DodgeDuration = 12

	# Agachado
	crawling = true
	crawlingSpeedModifier = ESCALA / 2  # mitad de velocidad

	print("TestCharacter inicializado")
