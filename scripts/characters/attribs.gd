extends RefCounted
class_name Attribs

enum WeightClass {
	LIGHT,
	MEDIUM,
	HEAVY
}

const WEIGHT_MULTIPLIERS: Dictionary = {
	WeightClass.LIGHT: 0.8,
	WeightClass.MEDIUM: 1.0,
	WeightClass.HEAVY: 1.3
}

enum StateEnum {
	IDLE,
	WALKING,
	CROUCHING,
	JUMPING,
	FALLING,
	SPOTDODGING,
	DODGING,
	SHIELDING,
	HITSTUN,
	BLOCKSTUN,
	ATTACKING_GROUNDED,
	ATTACKING_AIR
}
