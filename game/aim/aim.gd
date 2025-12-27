extends RefCounted
## Aiming by hand. Whoever steers writes here in every physics step before the pilot: the mouse, the right
## stick of a phone, or a bot. pilot/pilot.gd only reads it. With `manual` off nothing here has any effect.

static var manual := false
## Direction on the board: x to the right, y towards the camera, like the movement. The length does not
## count. Zero: no direction, the mech keeps the last one.
static var hand := Vector2.ZERO
## Fires as long as it is true.
static var trigger := false
## Metres from the mech to the place that is meant, for the mouse. 0: only a direction, as from a stick. The
## shell of 炮 then bursts at the first enemy on its way.
static var far := 0.0


## Nobody steers. For a new game, a menu, and when the window loses the focus.
static func rest() -> void:
	hand = Vector2.ZERO
	trigger = false
	far = 0.0
