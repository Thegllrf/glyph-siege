extends RefCounted
## The rounds of the siege, in seconds of fighting.
const SECONDS: Array[int] = [30, 35, 40, 45, 50, 50, 55, 55, 60, 60]


static func count() -> int:
	return SECONDS.size()


## The clock at which this round ends, counted from 1. 0 gives the start of the first.
static func ends(number: int) -> int:
	var total := 0
	for i in mini(number, SECONDS.size()):
		total += SECONDS[i]
	return total
