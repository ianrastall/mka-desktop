extends RefCounted
## A value that is held, and goes over softly to the next one at given times.

var first := 0.0
var starts := PackedFloat64Array()
var lasts := PackedFloat64Array()      # How long each change takes,
var steps := PackedFloat64Array()      # by how much it changes the value,
var after := PackedFloat64Array()      # and what the value is when it is done.
var longest := 0.0


func _init(value: float) -> void:
	first = value


## Later changes must be given later.
func to(start: float, takes: float, value: float) -> void:
	steps.append(value - (after[-1] if after else first))
	starts.append(start)
	lasts.append(maxf(takes, 1e-4))
	after.append(value)
	longest = maxf(longest, takes)


func at(t: float) -> float:
	var i := starts.bsearch(t, false) - 1
	if i < 0:
		return first
	var value := after[i]
	while i >= 0 and starts[i] > t - longest:      # What is not done yet.
		value -= steps[i] * (1.0 - ease_in((t - starts[i]) / lasts[i]))
		i -= 1
	return value


static func ease_in(f: float) -> float:
	f = clampf(f, 0.0, 1.0)
	return f * f * f * (10.0 - 15.0 * f + 6.0 * f * f)
