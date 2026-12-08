--!strict

export type HandId = "L" | "R"
export type HandState = "Free" | "Reaching" | "Holding" | "Slipping" | "Torn"
export type BodyState = "Grounded" | "Hanging" | "Falling" | "Dead"
export type SurfaceType = "Dry" | "Rust" | "Wet" | "Ice" | "Insulation" | "Fragile"
export type GloveName = "Base" | "Rubber" | "Claw" | "Soft"
export type TearReason = "StaminaEmpty" | "SlipBreak" | "SlipEnd" | "GripLost" | "Violation"
export type LossKind = "tear" | "release" | "dash"
export type GripState = "Free" | "Gripping"
export type LeanKey = "W" | "A" | "S" | "D"

export type Hand = {
	state: HandState,
	stamina: number,
	slip: number,
	surface: SurfaceType?,
	pressed: boolean,
	searching: boolean,
	reachStartedAt: number,
	tornAt: number,
}

export type Hands = {
	L: Hand,
	R: Hand,
}

export type StaminaContext = {
	standing: boolean,
	onRest: boolean,
	glove: GloveName,
}

return {}
