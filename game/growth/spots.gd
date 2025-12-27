extends RefCounted
## Where the parts of gear.glb sit on each mech, in the units and the axes of its model.
## A part: its shape, the node that carries it, its foot, where it points, where it looks, its size.
## With a star behind the node the part stands on the right, and mirrored on the left.

const WEAPON := {"車": ["RailL", "RailR"], "馬": ["RailL"], "炮": ["RailR"], "象": []}
const LONGER := [1.0, 1.06, 1.12, 1.2] ## The weapon itself, for each step of "power".

const ITEMS := {
	"車": {
		"power": [
			[["fang", "Rail*", Vector3(2.52, 4.30, -2.05), Vector3(.75, .55, .30), Vector3(-.7, .7, .1), 1.0],
				["fang", "Rail*", Vector3(2.66, 4.50, -2.50), Vector3(.75, .60, -.05), Vector3(-.7, .7, .1), 1.0]],
			[["edge", "Rail*", Vector3(2.60, 4.36, -2.10), Vector3(.55, .55, -.75), Vector3(-.7, .7, .1), 1.35]],
			[["edge", "Rail*", Vector3(2.28, 4.02, -2.05), Vector3(.10, .22, -1.0), Vector3(-.7, .7, .1), 1.45]],
		],
		"rate": [
			[["coil", "Fore*", Vector3(2.24, 4.03, -1.48), Vector3(.34, .03, -.94), Vector3.UP, .34]],
			[["coil", "Fore*", Vector3(2.10, 4.01, -1.20), Vector3(.55, .05, -.80), Vector3.UP, .40]],
			[["feeder", "Stroke_1*", Vector3(1.40, 4.18, -.72), Vector3(.05, 1.0, -.2), Vector3.BACK, 1.2]],
		],
		"blast": [
			[["pod", "Stroke_1*", Vector3(.88, 4.10, -.62), Vector3(.10, .85, .45), Vector3(0, -.55, .8), 1.05]],
			[["pod", "Cart*", Vector3(1.70, 3.10, -.35), Vector3(.35, .78, .55), Vector3(0, -.55, .8), 1.05]],
			[["pod", "Cart*", Vector3(.85, 3.75, -1.35), Vector3(.15, .90, .40), Vector3(0, -.55, .8), 1.45]],
		],
		"guard": [
			[["plate", "Arm*", Vector3(1.98, 3.55, -.62), Vector3(.35, 1.0, -.15), Vector3(.1, .15, 1.0), 1.0]],
			[["plate", "Cart*", Vector3(2.66, 2.55, 1.75), Vector3(.10, .72, -.68), Vector3(.1, .68, .72), 1.35],
				["skirt", "Cart*", Vector3(1.50, .80, 1.72), Vector3(.35, -.85, .3), Vector3(.3, .4, .9), .80]],
			[["wall", "Cart*", Vector3(2.70, .22, 2.20), Vector3(.08, 1.0, -.10), Vector3(.25, .2, 1.0), 1.05]],
		],
		"swift": [
			[["thruster", "Cart*", Vector3(1.30, 2.10, -.45), Vector3(.35, .20, -.90), Vector3.UP, 1.25]],
			[["fin", "Cart*", Vector3(1.45, 3.10, -.75), Vector3(.60, .55, -.65), Vector3(-.2, .6, 1.0), 1.25]],
			[["thruster", "Cart*", Vector3(1.15, 1.30, .10), Vector3(.30, .05, -.95), Vector3.UP, 1.45]],
		],
		"wing": [
			[["flag", "Cart*", Vector3(.40, 3.85, -1.05), Vector3(.22, 1.0, -.25), Vector3.BACK, 1.35]],
			[["flag", "Cart*", Vector3(.62, 3.80, -1.05), Vector3(.66, 1.0, -.25), Vector3.BACK, 1.35]],
			[["flag", "Cart*", Vector3(.85, 3.70, -1.05), Vector3(1.25, .9, -.25), Vector3.BACK, 1.35]],
		],
	},
	"馬": {
		"power": [
			[["fang", "RailL", Vector3(3.50, 2.45, .05), Vector3(.62, .62, .50), Vector3(-.6, 0, .8), 1.3],
				["fang", "RailL", Vector3(3.50, 1.95, .05), Vector3(.62, -.62, .50), Vector3(-.6, 0, .8), -1.3]],
			[["edge", "RailL", Vector3(2.35, 2.55, -.86), Vector3(.78, .16, .62), Vector3.UP, 1.7]],
			[["edge", "RailL", Vector3(2.75, 2.20, -.95), Vector3(.88, .04, .50), Vector3.UP, 1.6],
				["edge", "RailL", Vector3(2.15, 2.20, -.40), Vector3(.66, .04, .74), Vector3.UP, 1.6]],
		],
		"rate": [
			[["coil", "RailL", Vector3(2.95, 2.20, -.39), Vector3(.78, .02, .62), Vector3.UP, .52]],
			[["coil", "RailL", Vector3(2.35, 2.19, -.87), Vector3(.78, .02, .62), Vector3.UP, .56]],
			[["feeder", "ForeL", Vector3(1.25, 2.55, -1.75), Vector3(-.1, 1.0, 0), Vector3(-.6, 0, .8), 1.7]],
		],
		"blast": [
			[["pod", "Cart", Vector3(2.35, 1.45, -2.7), Vector3(.10, .80, .55), Vector3(0, -.55, .8), 1.4]],
			[["pod", "Cart", Vector3(3.45, 1.15, -3.2), Vector3(.35, .80, .50), Vector3(0, -.55, .8), 1.4]],
			[["pod", "Cart", Vector3(2.85, 2.20, -3.7), Vector3(.18, .85, .45), Vector3(0, -.55, .8), 1.8]],
		],
		"guard": [
			[["plate", "Cart", Vector3(2.75, 1.45, -1.9), Vector3(.12, -1.0, .1), Vector3(.30, .2, .95), 1.5]],
			[["plate", "Shin_7", Vector3(-2.25, -1.55, 1.05), Vector3(-.55, -.80, .55), Vector3(-.2, .6, .9), 1.0],
				["plate", "Head", Vector3(-.95, 2.55, .15), Vector3(-.75, .10, .55), Vector3(.1, 1.0, .5), 1.0]],
			[["wall", "Cart", Vector3(3.55, .85, -2.4), Vector3(.25, -1.0, .1), Vector3(.30, .2, .95), 1.1],
				["wall", "Cart", Vector3(-1.75, 1.75, -1.1), Vector3(-.25, -1.0, .1), Vector3(-.5, .1, .9), 1.0]],
		],
		"swift": [
			[["thruster", "Cart", Vector3(3.25, 1.0, -3.1), Vector3(.85, .30, -.40), Vector3.UP, 1.5],
				["thruster", "Cart", Vector3(2.60, 1.1, -3.9), Vector3(.75, .35, -.70), Vector3.UP, 1.5]],
			[["fin", "Cart", Vector3(3.05, 1.35, -2.8), Vector3(.70, .80, -.3), Vector3(-.2, .3, 1.0), 1.6],
				["fin", "Cart", Vector3(-1.05, 1.45, -1.2), Vector3(-.70, .80, -.3), Vector3(.2, .3, 1.0), -1.3]],
			[["thruster", "Cart", Vector3(3.65, .15, -2.8), Vector3(1.0, .05, -.35), Vector3.UP, 1.7]],
		],
		"wing": [
			[["flag", "Cart", Vector3(1.55, 1.55, -2.9), Vector3(.12, 1.0, -.15), Vector3.BACK, 1.35],
				["flag", "Cart", Vector3(1.25, 1.55, -2.6), Vector3(-.30, 1.0, -.15), Vector3.BACK, -1.35]],
			[["flag", "Cart", Vector3(1.85, 1.50, -3.0), Vector3(.55, 1.0, -.15), Vector3.BACK, 1.35]],
			[["flag", "Cart", Vector3(2.15, 1.40, -3.1), Vector3(1.05, .95, -.15), Vector3.BACK, 1.35]],
		],
	},
	"炮": {
		"power": [
			[["brake", "RailR", Vector3(4.05, 3.12, .78), Vector3(.649, 0, .761), Vector3.UP, .62]],
			[["edge", "RailR", Vector3(1.60, 3.75, -2.10), Vector3(.649, .05, .761), Vector3.UP, 2.0]],
			[["edge", "RailR", Vector3(2.35, 3.10, -2.45), Vector3(.72, 0, .70), Vector3.UP, 1.9],
				["edge", "RailR", Vector3(1.40, 3.10, -1.55), Vector3(.57, 0, .82), Vector3.UP, 1.9]],
		],
		"rate": [
			[["coil", "RailR", Vector3(3.10, 3.12, -.33), Vector3(.649, 0, .761), Vector3.UP, .62]],
			[["coil", "RailR", Vector3(2.45, 3.12, -1.10), Vector3(.649, 0, .761), Vector3.UP, .66]],
			[["feeder", "Head", Vector3(-1.45, 2.65, -3.3), Vector3(-.2, 1.0, 0), Vector3(.2, 0, 1.0), 2.0]],
		],
		"blast": [
			[["pod", "Cart*", Vector3(3.10, -1.20, -1.6), Vector3(.08, .85, .50), Vector3(0, -.55, .8), 1.3]],
			[["pod", "Cart*", Vector3(3.15, -.75, -2.8), Vector3(.12, .85, .50), Vector3(0, -.55, .8), 1.5]],
			[["pod", "Cart*", Vector3(3.10, .10, -4.1), Vector3(.18, .85, .45), Vector3(0, -.55, .8), 1.9]],
		],
		"guard": [
			[["plate", "Head*", Vector3(1.35, 1.75, -2.1), Vector3(.35, 1.0, -.15), Vector3(.2, .2, 1.0), 1.3]],
			[["plate", "Cart*", Vector3(3.15, -2.95, 1.05), Vector3(.05, 1.0, -.35), Vector3(.1, .3, 1.0), 1.35],
				["skirt", "Cart*", Vector3(3.75, -1.15, -1.6), Vector3(.30, -1.0, 0), Vector3(1.0, .4, .2), 1.5]],
			[["wall", "Cart*", Vector3(4.05, -3.05, .15), Vector3(.22, 1.0, -.2), Vector3(.45, .2, .9), 1.25]],
		],
		"swift": [
			[["thruster", "Cart*", Vector3(3.2, -.95, -4.6), Vector3(.75, .45, -.8), Vector3.UP, 1.7]],
			[["fin", "Cart*", Vector3(3.55, -1.05, -3.3), Vector3(.85, .75, -.4), Vector3(-.2, .5, 1.0), 1.7]],
			[["thruster", "Cart*", Vector3(3.8, -1.75, -3.6), Vector3(1.0, .20, -.5), Vector3.UP, 1.8]],
		],
		"wing": [
			[["flag", "Head*", Vector3(1.05, 2.60, -5.4), Vector3(.20, 1.0, -.15), Vector3.BACK, 1.4]],
			[["flag", "Head*", Vector3(1.35, 2.50, -5.3), Vector3(.62, 1.0, -.15), Vector3.BACK, 1.4]],
			[["flag", "Head*", Vector3(1.55, 2.30, -5.2), Vector3(1.20, .9, -.15), Vector3.BACK, 1.4]],
		],
	},
	"象": {
		"power": [
			[["edge", "Head", Vector3(-3.30, 1.36, 1.70), Vector3(-.60, -.05, .75), Vector3(.2, 1.0, .2), 1.2],
				["edge", "Head", Vector3(-4.00, 1.68, .85), Vector3(-.80, -.05, .55), Vector3(.2, 1.0, .2), 1.2]],
			[["fang", "RailL", Vector3(-2.45, -3.45, .30), Vector3(-.40, .15, 1.0), Vector3.UP, 1.0],
				["fang", "RailL", Vector3(-1.75, -3.45, .40), Vector3(.05, .15, 1.0), Vector3.UP, 1.0],
				["fang", "RailR", Vector3(1.55, -3.45, .30), Vector3(-.05, .15, 1.0), Vector3.UP, 1.0],
				["fang", "RailR", Vector3(2.25, -3.45, .20), Vector3(.40, .15, 1.0), Vector3.UP, -1.0]],
			[["edge", "Head", Vector3(-2.15, 1.35, .75), Vector3(-.72, -.30, .75), Vector3(.2, 1.0, .2), 1.7],
				["edge", "Head", Vector3(-2.85, 1.55, .15), Vector3(-.95, -.25, .50), Vector3(.2, 1.0, .2), 1.7]],
		],
		"rate": [
			[["coil", "ForeL", Vector3(-2.00, -2.45, -.52), Vector3(-.06, -1.0, .1), Vector3.BACK, .92],
				["coil", "ForeR", Vector3(1.85, -2.45, -.58), Vector3(.06, -1.0, .1), Vector3.BACK, .92]],
			[["coil", "ShinL", Vector3(1.38, -2.45, -4.48), Vector3(.1, -1.0, -.1), Vector3.BACK, .92],
				["coil", "ShinR", Vector3(3.28, -2.45, -3.23), Vector3(.1, -1.0, -.1), Vector3.BACK, .92]],
			[["feeder", "Cart", Vector3(.70, 1.95, -2.2), Vector3(-.1, 1.0, 0), Vector3(-.3, 0, 1.0), 1.9]],
		],
		"blast": [
			[["pod", "Cart", Vector3(1.95, 1.95, -2.2), Vector3(.15, .80, .55), Vector3(0, -.55, .8), 1.4]],
			[["pod", "Cart", Vector3(3.00, 1.65, -2.9), Vector3(.35, .80, .50), Vector3(0, -.55, .8), 1.5]],
			[["pod", "Cart", Vector3(2.35, 2.60, -3.7), Vector3(.18, .85, .45), Vector3(0, -.55, .8), 1.9]],
		],
		"guard": [
			[["plate", "Cart", Vector3(2.75, 1.65, -1.6), Vector3(.12, -1.0, .1), Vector3(.30, .2, .95), 1.6]],
			[["plate", "ForeL", Vector3(-2.05, -1.35, .45), Vector3(-.05, -1.0, .1), Vector3(-.2, .1, 1.0), 1.15],
				["plate", "ForeR", Vector3(1.85, -1.35, .35), Vector3(.05, -1.0, .1), Vector3(.2, .1, 1.0), 1.15],
				["plate", "Head", Vector3(-1.75, 3.15, .25), Vector3(-.45, -.55, .6), Vector3(-.4, .7, .7), 1.0]],
			[["wall", "Cart", Vector3(3.75, .95, -2.2), Vector3(.18, -1.0, .1), Vector3(.30, .2, .95), 1.25],
				["skirt", "Cart", Vector3(2.55, .10, -1.6), Vector3(.1, -1.0, .1), Vector3(.30, .2, .95), 1.4]],
		],
		"swift": [
			[["thruster", "Cart", Vector3(3.55, 1.0, -3.4), Vector3(.95, .35, -.35), Vector3.UP, 1.6],
				["thruster", "Cart", Vector3(2.90, 1.4, -4.3), Vector3(.75, .35, -.70), Vector3.UP, 1.6]],
			[["fin", "Cart", Vector3(3.15, 1.55, -3.2), Vector3(.75, .75, -.3), Vector3(-.2, .3, 1.0), 1.7]],
			[["thruster", "Cart", Vector3(3.85, .10, -3.0), Vector3(1.0, .10, -.25), Vector3.UP, 1.8]],
		],
		"wing": [
			[["flag", "Cart", Vector3(1.75, 2.30, -3.5), Vector3(.18, 1.0, -.15), Vector3.BACK, 1.4],
				["flag", "Cart", Vector3(1.25, 2.30, -3.3), Vector3(-.28, 1.0, -.15), Vector3.BACK, -1.4]],
			[["flag", "Cart", Vector3(2.10, 2.25, -3.6), Vector3(.62, 1.0, -.15), Vector3.BACK, 1.4]],
			[["flag", "Cart", Vector3(2.35, 2.10, -3.6), Vector3(1.20, .9, -.15), Vector3.BACK, 1.4]],
		],
	},
}
## Of the elements, from 10 and from 30 tokens on. 1 is the large growth, 2 the small one.
const GROWN := {
	"車": [
		[[1, "Stroke_1*", Vector3(1.55, 4.05, -.72), Vector3(.10, 1.0, -.1), Vector3.BACK, 1.0],
			[2, "Cart*", Vector3(1.60, 1.70, 1.05), Vector3(.75, .55, .35), Vector3(0, .3, 1.0), 1.1]],
		[[1, "Cart*", Vector3(.95, 3.60, -1.05), Vector3(.45, 1.0, -.1), Vector3.BACK, 1.8],
			[2, "Cart*", Vector3(2.62, 3.12, .35), Vector3(.30, 1.0, 0), Vector3.BACK, 1.3]],
	],
	"馬": [
		[[1, "Cart", Vector3(.75, 1.75, -1.9), Vector3(.05, 1.0, -.1), Vector3.BACK, 1.3],
			[2, "Cart", Vector3(3.30, 1.10, -2.9), Vector3(.75, .85, 0), Vector3.BACK, 1.6],
			[2, "Cart", Vector3(-1.35, 1.30, -1.1), Vector3(-.85, .65, 0), Vector3.BACK, 1.4]],
		[[1, "Cart", Vector3(2.35, 1.35, -3.3), Vector3(.35, 1.0, -.1), Vector3.BACK, 2.1],
			[2, "Shin_7", Vector3(-2.60, -1.85, .90), Vector3(-.90, .45, .2), Vector3.BACK, 1.3],
			[2, "Cart", Vector3(3.70, .10, -2.6), Vector3(1.0, .30, 0), Vector3.BACK, 1.6]],
	],
	"炮": [
		[[1, "Cart*", Vector3(2.95, -1.05, -3.2), Vector3(.25, 1.0, -.1), Vector3.BACK, 1.5],
			[2, "Cart*", Vector3(3.30, -1.35, .30), Vector3(.45, 1.0, .1), Vector3.BACK, 1.4]],
		[[1, "Head*", Vector3(1.35, 2.70, -4.9), Vector3(.60, 1.0, -.1), Vector3.BACK, 2.1],
			[2, "Cart*", Vector3(3.80, -1.95, -1.1), Vector3(1.0, .45, .1), Vector3.BACK, 1.6]],
	],
	"象": [
		[[1, "Cart", Vector3(2.35, 1.65, -2.7), Vector3(.30, 1.0, -.1), Vector3.BACK, 1.5],
			[2, "Head", Vector3(-1.45, 3.20, -.60), Vector3(-.05, 1.0, -.1), Vector3.BACK, 1.3],
			[2, "Cart", Vector3(3.55, .80, -2.9), Vector3(.90, .60, 0), Vector3.BACK, 1.6]],
		[[1, "Cart", Vector3(1.65, 2.30, -3.7), Vector3(.05, 1.0, -.1), Vector3.BACK, 2.2],
			[2, "ForeL", Vector3(-2.70, -1.60, -.50), Vector3(-1.0, .50, 0), Vector3.BACK, 1.5],
			[2, "ForeR", Vector3(2.55, -1.60, -.60), Vector3(1.0, .50, 0), Vector3.BACK, 1.5]],
	],
}
const RING := {
	"車": ["halo", "Cart", Vector3(0, 3.3, -1.7), Vector3.UP, Vector3.BACK, 2.6],
	"馬": ["halo", "Cart", Vector3(1.0, 1.9, -3.0), Vector3.UP, Vector3.BACK, 2.6],
	"炮": ["halo", "Head", Vector3(.1, 2.9, -5.2), Vector3.UP, Vector3.BACK, 2.6],
	"象": ["halo", "Cart", Vector3(1.4, 2.5, -3.6), Vector3.UP, Vector3.BACK, 2.6],
}
