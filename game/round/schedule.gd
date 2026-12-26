extends RefCounted
## The rounds of the siege, in seconds of fighting.
const SECONDS: Array[int] = [30, 35, 40, 45, 50, 50, 55, 55, 60, 60]


static func count() -> int:
	return SECONDS.size()


## The rounds after the victory are as long as the last one.
static func seconds(number: int) -> int:
	return SECONDS[clampi(number, 1, count()) - 1]


## The clock at which this round ends, counted from 1. 0 gives the start of the first.
static func ends(number: int) -> int:
	var total := 0
	for i in number:
		total += seconds(i + 1)
	return total
