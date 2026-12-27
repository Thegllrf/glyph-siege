extends RefCounted
## Where the parts of gear.glb sit on each mech, in the units and the axes of its model.
## A part: its shape, the node that carries it, its foot, where it points, where it looks, its size.
## With a star behind the node the part stands on the right, and mirrored on the left.

const WEAPON := {"車": ["RailL", "RailR"], "馬": ["RailL"], "炮": ["RailR"], "象": []}
const LONGER := [1.0, 1.06, 1.12, 1.2] ## The weapon itself, for each step of "power".

const ITEMS := {
	"車": {
		"power": [
			[["fang", "Rail*", Vector3(4.05, 2.00, -.32), Vector3(.95, .35, -.1), Vector3.BACK, 1.1],
				["fang", "Rail*", Vector3(3.80, 2.10, -.32), Vector3(-.35, 1.0, -.1), Vector3.BACK, -1.0]],
			[["edge", "Rail*", Vector3(4.32, 2.05, -.36), Vector3(.52, .88, -.18), Vector3.BACK, 1.35]],
			[["edge", "Rail*", Vector3(3.62, 2.35, -.36), Vector3(.30, .88, -.18), Vector3.BACK, 1.35]],
		],
		"rate": [
			[["coil", "Fore*", Vector3(3.62, 1.86, -.45), Vector3(.75, -.80, .80), Vector3.BACK, .50]],
			[["coil", "Fore*", Vector3(3.30, 2.20, -.78), Vector3(.75, -.80, .80), Vector3.BACK, .56]],
			[["feeder", "Arm*", Vector3(2.70, 2.20, -.75), Vector3(-.2, 1.0, .1), Vector3.BACK, 1.5]],
		],
		"blast": [
			[["pod", "Cart*", Vector3(1.55, .55, -2.9), Vector3(.12, .80, .55), Vector3(0, -.55, .8), 1.4]],
			[["pod", "Cart*", Vector3(2.55, .20, -2.6), Vector3(.45, .80, .50), Vector3(0, -.55, .8), 1.2]],
			[["pod", "Cart*", Vector3(1.85, 1.50, -3.8), Vector3(.18, .85, .45), Vector3(0, -.55, .8), 1.7]],
		],
		"guard": [
			[["plate", "Arm*", Vector3(2.55, 1.55, .05), Vector3(.35, 1.0, -.15), Vector3(.1, .15, 1.0), 1.3]],
			[["plate", "Cart*", Vector3(3.40, -.35, .15), Vector3(.35, .9, -.6), Vector3(.2, .5, .9), 1.5],
				["skirt", "Cart*", Vector3(1.55, -2.55, 1.0), Vector3(.75, -.75, .3), Vector3(.5, .5, .9), 1.1]],
			[["wall", "Cart*", Vector3(3.75, -3.15, 1.05), Vector3(.12, 1.0, -.25), Vector3(.35, .25, 1.0), 1.15]],
		],
		"swift": [
			[["thruster", "Cart*", Vector3(3.0, .25, -2.9), Vector3(.75, .35, -.9), Vector3.UP, 1.5]],
			[["fin", "Cart*", Vector3(3.75, -.10, -2.2), Vector3(.75, .65, -.55), Vector3(-.2, .6, 1.0), 1.5]],
			[["thruster", "Cart*", Vector3(3.9, -.75, -2.6), Vector3(1.0, .15, -.8), Vector3.UP, 1.6]],
		],
		"wing": [
			[["flag", "Cart*", Vector3(.75, .30, -4.6), Vector3(.22, 1.0, -.15), Vector3.BACK, 1.45]],
			[["flag", "Cart*", Vector3(1.05, .20, -4.5), Vector3(.66, 1.0, -.15), Vector3.BACK, 1.45]],
			[["flag", "Cart*", Vector3(1.25, .05, -4.4), Vector3(1.25, .9, -.15), Vector3.BACK, 1.45]],
		],
	},
	"馬": {
		"power": [
			[["fang", "RailL", Vector3(3.01, .47, -.06), Vector3(.60, .62, .55), Vector3(-.60, 0, .80), .90],
				["fang", "RailL", Vector3(3.03, .03, -.05), Vector3(.60, -.62, .55), Vector3(-.60, 0, .80), -.90]],
			[["edge", "RailL", Vector3(2.10, .57, -1.00), Vector3(.70, .16, .72), Vector3.UP, 1.15]],
			[["edge", "RailL", Vector3(2.44, .21, -1.17), Vector3(.80, .04, .60), Vector3.UP, 1.10],
				["edge", "RailL", Vector3(1.92, .21, -.66), Vector3(.58, .04, .82), Vector3.UP, 1.10]],
		],
		"rate": [
			[["coil", "RailL", Vector3(2.53, .24, -.56), Vector3(.70, .05, .72), Vector3.UP, .27]],
			[["coil", "RailL", Vector3(1.95, .20, -1.15), Vector3(.70, .05, .72), Vector3.UP, .29]],
			[["feeder", "ForeL", Vector3(1.58, .37, -1.53), Vector3(-.10, 1.00, 0), Vector3(-.60, 0, .80), 1.10]],
		],
		"blast": [
			[["pod", "Cart", Vector3(1.20, -.26, -1.42), Vector3(.10, .80, .55), Vector3(0, -.55, .80), 1.00]],
			[["pod", "Cart", Vector3(2.05, -.45, -1.91), Vector3(.35, .80, .50), Vector3(0, -.55, .80), 1.00]],
			[["pod", "Cart", Vector3(1.60, .04, -2.40), Vector3(.18, .85, .45), Vector3(0, -.55, .80), 1.30]],
		],
		"guard": [
			[["plate", "Cart", Vector3(-.42, -.53, 1.15), Vector3(-1.00, .13, .41), Vector3(.19, .45, .87), .74]],
			[["plate", "Head", Vector3(-1.34, 2.41, .16), Vector3(-.35, -.81, .48), Vector3(-.87, .47, .16), .42],
				["plate", "Stroke_1", Vector3(-1.20, -.04, 1.23), Vector3(-.10, 1.00, 0), Vector3(-.15, .40, 1.00), .60]],
			[["wall", "Cart", Vector3(.62, -.60, .79), Vector3(1.00, -.13, -.41), Vector3(.19, .45, .87), .60],
				["wall", "Stroke_5", Vector3(.34, -.20, .61), Vector3(-.18, 1.00, -.12), Vector3(.19, .45, .87), .52]],
		],
		"swift": [
			[["thruster", "Cart", Vector3(1.95, -.45, -1.32), Vector3(.85, .30, -.40), Vector3.UP, .95],
				["thruster", "Cart", Vector3(1.75, -.58, -1.71), Vector3(.75, .20, -.70), Vector3.UP, .95]],
			[["fin", "Shin_7", Vector3(-2.22, -2.05, 1.36), Vector3(.75, .70, -.35), Vector3(-.20, .30, 1.00), .55],
				["fin", "Shin_10", Vector3(1.44, -2.45, -.06), Vector3(.75, .70, -.35), Vector3(-.20, .30, 1.00), .55]],
			[["thruster", "Cart", Vector3(2.05, -.82, -1.40), Vector3(1.00, -.05, -.35), Vector3.UP, 1.10]],
		],
		"wing": [
			[["flag", "Cart", Vector3(1.95, -.40, -1.62), Vector3(.30, 1.00, -.25), Vector3.BACK, 1.00],
				["flag", "Cart", Vector3(1.75, -.38, -1.84), Vector3(.05, 1.00, -.35), Vector3.BACK, 1.00]],
			[["flag", "Cart", Vector3(2.00, -.46, -1.74), Vector3(.65, 1.00, -.25), Vector3.BACK, 1.00]],
			[["flag", "Cart", Vector3(2.05, -.52, -1.85), Vector3(1.05, .85, -.25), Vector3.BACK, 1.00]],
		],
	},
	"炮": {
		"power": [
			[["brake", "RailR", Vector3(-4.59, 6.74, -.64), Vector3(-.7, .5, .5), Vector3.UP, .6]],
			[["edge", "RailR", Vector3(-1.47, 5.33, -2.86), Vector3(-.7, .5, .5), Vector3(.41, .86, -.29), 2]],
			[["edge", "RailR", Vector3(-1.28, 4.67, -2.14), Vector3(-.67, .5, .54), Vector3(.58, 0, .81), 1.8],
				["edge", "RailR", Vector3(-2.1, 4.67, -3.28), Vector3(-.73, .5, .46), Vector3(-.58, 0, -.81), 1.8]],
		],
		"rate": [
			[["coil", "RailR", Vector3(-3.25, 5.79, -1.59), Vector3(-.7, .5, .5), Vector3.UP, .56]],
			[["coil", "RailR", Vector3(-3.87, 6.23, -1.15), Vector3(-.7, .5, .5), Vector3.UP, .52]],
			[["feeder", "Head", Vector3(-2.11, 4.17, -3.79), Vector3(-.2, 1, 0), Vector3(-.81, 0, .58), 1.35]],
		],
		"blast": [
			[["pod", "Cart*", Vector3(3.18, 1.62, -.75), Vector3(.1, .85, .5), Vector3(0, -.55, .8), 1]],
			[["pod", "Cart*", Vector3(3.18, 1.66, -1.75), Vector3(.14, .85, .5), Vector3(0, -.55, .8), 1.15]],
			[["pod", "Cart*", Vector3(2.75, 2, -2.85), Vector3(.18, .85, .45), Vector3(0, -.55, .8), 1.4]],
		],
		"guard": [
			[["plate", "Head", Vector3(-1.35, 3.97, -1.78), Vector3(.23, 1, .15), Vector3(.09, 0, 1.16), 1.1],
				["plate", "Head", Vector3(-2.46, 3.97, -3.33), Vector3(-.06, 1, -.26), Vector3(-1.07, 0, -.46), 1.1]],
			[["plate", "Cart*", Vector3(3.25, .25, 1), Vector3(.05, 1, -.35), Vector3(.1, .3, 1), 1.05],
				["skirt", "Cart*", Vector3(3.26, 1.52, -1), Vector3(.25, -1, 0), Vector3(1, .4, .1), 1.4]],
			[["wall", "Cart*", Vector3(3.95, .15, -.15), Vector3(.22, 1, -.2), Vector3(.45, .2, .9), 1]],
		],
		"swift": [
			[["thruster", "Cart*", Vector3(2.55, 1.35, -3), Vector3(.75, .45, -.8), Vector3.UP, 1.3]],
			[["fin", "Cart*", Vector3(3.05, 1.6, -2.5), Vector3(.85, .75, -.4), Vector3(-.2, .5, 1), 1.3]],
			[["thruster", "Cart*", Vector3(3.1, 1, -2.6), Vector3(1, .2, -.5), Vector3.UP, 1.35]],
		],
		"wing": [
			[["flag", "Head", Vector3(-.56, 3.97, -2.91), Vector3(.24, 1, .08), Vector3.BACK, 1.05],
				["flag", "Head", Vector3(-1.14, 3.97, -3.72), Vector3(.01, 1, -.25), Vector3.BACK, 1.05]],
			[["flag", "Head", Vector3(-.56, 3.97, -2.91), Vector3(.48, 1, .42), Vector3.BACK, 1.05],
				["flag", "Head", Vector3(-1.14, 3.97, -3.72), Vector3(-.24, 1, -.59), Vector3.BACK, 1.05]],
			[["flag", "Head", Vector3(-.56, 3.97, -2.91), Vector3(.82, 1, .89), Vector3.BACK, 1.05],
				["flag", "Head", Vector3(-1.14, 3.97, -3.72), Vector3(-.58, 1, -1.06), Vector3.BACK, 1.05]],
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
		[[1, "Arm*", Vector3(2.15, 1.85, -.75), Vector3(.10, 1.0, -.1), Vector3.BACK, 1.1],
			[2, "Cart*", Vector3(2.30, -2.75, .75), Vector3(.75, .55, .35), Vector3(0, .3, 1.0), 1.4]],
		[[1, "Cart*", Vector3(1.0, .55, -3.6), Vector3(.45, 1.0, -.1), Vector3.BACK, 2.1],
			[2, "Cart*", Vector3(3.35, .15, -1.5), Vector3(.45, 1.0, 0), Vector3.BACK, 1.7]],
	],
	"馬": [
		[[1, "Cart", Vector3(1.35, -.28, -1.59), Vector3(.25, 1.00, -.20), Vector3.BACK, 1.10],
			[2, "Cart", Vector3(2.05, -.47, -1.26), Vector3(.80, .75, 0), Vector3.BACK, 1.10],
			[2, "Cart", Vector3(-1.62, -.04, .91), Vector3(-.85, .55, .10), Vector3.BACK, .80]],
		[[1, "Cart", Vector3(1.80, -.33, -1.97), Vector3(.60, 1.00, -.10), Vector3.BACK, 1.50],
			[2, "Shin_7", Vector3(-1.98, -1.26, 1.55), Vector3(-.90, .45, .20), Vector3.BACK, .80],
			[2, "Cart", Vector3(2.10, -.77, -1.13), Vector3(1.00, .20, 0), Vector3.BACK, 1.10]],
	],
	"炮": [
		[[1, "Cart*", Vector3(2.75, 1.75, -2.5), Vector3(.25, 1, -.1), Vector3.BACK, 1.2],
			[2, "Cart*", Vector3(3.2, 1.6, .25), Vector3(.45, 1, .1), Vector3.BACK, 1.1]],
		[[1, "Head", Vector3(-.54, 3.72, -2.54), Vector3(.43, 1, .43), Vector3.BACK, 1.5],
			[1, "Head", Vector3(-1.47, 3.72, -3.85), Vector3(-.27, 1, -.55), Vector3.BACK, 1.5],
			[2, "Cart*", Vector3(3.2, 1.15, -1.1), Vector3(1, .45, .1), Vector3.BACK, 1.3]],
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
	"車": ["halo", "Cart", Vector3(0, 1.3, -3.4), Vector3.UP, Vector3.BACK, 2.6],
	"馬": ["halo", "Cart", Vector3(.10, .89, -1.89), Vector3.UP, Vector3.BACK, 2.00],
	"炮": ["halo", "Head", Vector3(-.4, 4.72, -3.63), Vector3.UP, Vector3.BACK, 2],
	"象": ["halo", "Cart", Vector3(1.4, 2.5, -3.6), Vector3.UP, Vector3.BACK, 2.6],
}
