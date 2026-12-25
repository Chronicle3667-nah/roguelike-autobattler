class_name UnitAction
extends RefCounted
## One attack, skill or ultimate being played by a BattleUnit: calls its
## events at their moments (e.g. the damage on the hit frame) in battle time.

## [seconds, Callable], in order. The unit stands still until the last one.
var _events: Array = []
var time := 0.0
## Dashes: moves from `dash_from` next to `dash_target` between these times.
var dash_target: BattleUnit
var dash_from := Vector2.ZERO
var dash_start := 0.0
var dash_end := 0.0


func add_event(at: float, call: Callable) -> void:
	_events.append([at, call])


func is_locked() -> bool:
	return not _events.is_empty()


func advance(delta: float) -> void:
	time += delta
	while not _events.is_empty() and _events[0][0] <= time:
		var event: Array = _events.pop_front()
		(event[1] as Callable).call()


func cancel() -> void:
	_events.clear()


## 0-1 progress of the dash, `ahead` seconds from now.
func dash_progress(ahead := 0.0) -> float:
	return clampf((time + ahead - dash_start) / maxf(dash_end - dash_start, 0.01), 0.0, 1.0)
