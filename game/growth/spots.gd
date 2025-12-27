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
	"象": { # On the tusks and the feet, along the flanks and over the rump: the strokes in front stay clear.
		"power": [
			[["edge", "Stroke_9", Vector3(-2.05, 1.95, 1.50), Vector3(-.80, .40, .25), Vector3(.2, 1.0, .2), 1.1],
				["edge", "Stroke_11", Vector3(2.00, 2.36, 1.26), Vector3(.60, .60, .25), Vector3(-.6, .8, .2), 1.1]],
			[["fang", "RailL", Vector3(-2.35, .22, 1.05), Vector3(-.80, .15, .60), Vector3.UP, .9],
				["fang", "RailL", Vector3(-1.95, .22, 1.30), Vector3(-.25, .15, 1.0), Vector3.UP, .9],
				["fang", "RailR", Vector3(2.10, .22, 1.30), Vector3(.25, .15, 1.0), Vector3.UP, .9],
				["fang", "RailR", Vector3(2.50, .22, 1.05), Vector3(.80, .15, .60), Vector3.UP, -.9]],
			[["edge", "Stroke_7", Vector3(-1.90, 2.46, 1.02), Vector3(-.75, .45, .25), Vector3(.2, 1.0, .2), 1.0],
				["edge", "Stroke_9", Vector3(-1.30, 1.90, 1.30), Vector3(-.90, .0, .30), Vector3(.2, 1.0, .2), 1.3]],
		],
		"rate": [
			[["coil", "ForeL", Vector3(-1.30, .92, .30), Vector3(-.60, -.55, .25), Vector3.BACK, .74],
				["coil", "ForeR", Vector3(1.42, .92, .30), Vector3(.60, -.55, .25), Vector3.BACK, .74]],
			[["coil", "ShinL", Vector3(-1.27, .98, -2.90), Vector3(0, -1.0, -.25), Vector3.BACK, .80],
				["coil", "ShinR", Vector3(1.27, .98, -2.90), Vector3(0, -1.0, -.25), Vector3.BACK, .80]],
			[["feeder", "Cart", Vector3(.0, 3.80, -2.1), Vector3(0, 1.0, -.2), Vector3(0, .2, 1.0), 1.5]],
		],
		"blast": [
			[["pod", "Cart", Vector3(.75, 3.58, -2.4), Vector3(.25, .80, .55), Vector3(0, -.55, .8), 1.2]],
			[["pod", "Cart", Vector3(-.75, 3.58, -2.4), Vector3(-.25, .80, .55), Vector3(0, -.55, .8), 1.2]],
			[["pod", "Cart", Vector3(.0, 3.28, -3.1), Vector3(.0, .85, .45), Vector3(0, -.55, .8), 1.6]],
		],
		"guard": [
			[["plate", "Cart*", Vector3(1.55, 3.05, -1.9), Vector3(.12, -1.0, .0), Vector3(1.0, .2, .15), 1.3]],
			[["plate", "Stroke_10", Vector3(-1.75, 2.10, -1.00), Vector3(.05, -1.0, .1), Vector3(-1.0, .1, .2), 1.05],
				["plate", "Stroke_12", Vector3(1.75, 2.10, -1.00), Vector3(-.05, -1.0, .1), Vector3(1.0, .1, .2), 1.05]],
			[["wall", "Cart*", Vector3(1.65, 2.75, -2.7), Vector3(.05, -1.0, .0), Vector3(1.0, .15, .1), 1.0],
				["skirt", "Cart*", Vector3(1.50, 1.95, -1.9), Vector3(.05, -1.0, .0), Vector3(1.0, .15, .1), 1.1]],
		],
		"swift": [
			[["thruster", "Cart*", Vector3(.70, 2.55, -3.75), Vector3(.30, .25, -.95), Vector3.UP, 1.4]],
			[["fin", "Cart*", Vector3(1.25, 3.05, -3.0), Vector3(.75, .70, -.5), Vector3(-.2, .3, 1.0), 1.4]],
			[["thruster", "Cart*", Vector3(1.50, 2.10, -3.7), Vector3(.55, .10, -.85), Vector3.UP, 1.5]],
		],
		"wing": [
			[["flag", "Cart*", Vector3(.45, 3.25, -3.0), Vector3(.22, 1.0, -.15), Vector3.BACK, 1.25]],
			[["flag", "Cart*", Vector3(.75, 3.15, -3.05), Vector3(.62, 1.0, -.15), Vector3.BACK, 1.25]],
			[["flag", "Cart*", Vector3(.95, 3.0, -3.1), Vector3(1.20, .9, -.15), Vector3.BACK, 1.25]],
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
		[[1, "Cart", Vector3(.35, 3.70, -2.3), Vector3(.10, 1.0, -.2), Vector3.BACK, 1.3],
			[2, "Cart*", Vector3(1.45, 3.00, -2.3), Vector3(.90, .60, 0), Vector3.BACK, 1.3]],
		[[1, "Cart", Vector3(.0, 3.25, -3.1), Vector3(.0, 1.0, -.25), Vector3.BACK, 1.9],
			[2, "Stroke_10", Vector3(-1.70, 2.30, -1.00), Vector3(-1.0, .50, -.1), Vector3.BACK, 1.2],
			[2, "Stroke_12", Vector3(1.70, 2.30, -1.00), Vector3(1.0, .50, -.1), Vector3.BACK, 1.2]],
	],
}
const RING := {
	"車": ["halo", "Cart", Vector3(0, 3.3, -1.7), Vector3.UP, Vector3.BACK, 2.6],
	"馬": ["halo", "Cart", Vector3(.10, .89, -1.89), Vector3.UP, Vector3.BACK, 2.00],
	"炮": ["halo", "Head", Vector3(-.4, 4.72, -3.63), Vector3.UP, Vector3.BACK, 2],
	"象": ["halo", "Cart", Vector3(0, 3.8, -2.6), Vector3.UP, Vector3.BACK, 2.6],
}
