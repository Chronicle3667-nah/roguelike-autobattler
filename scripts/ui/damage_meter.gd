class_name DamageMeter
extends PanelContainer
## GDD live damage meter: replaces the inspect panel during battle. Tabs
## Dealt / Taken / Healed, one bar per monster sorted high to low, updated
## live; it stays open after the wave. Reads the Arena's meter dictionary
## (MonsterInstance -> {dealt, taken, healed}).

const KEYS: Array[String] = ["dealt", "taken", "healed"]
const BAR_COLORS: Array[Color] = [Color("#e5533d"), Color("#7c6cff"), Color("#3fae5a")]
const ROW_HEIGHT := 30.0
const ICON_SIZE := 22.0
const REDRAW_SECONDS := 0.25

var _meter: Dictionary = {}
var _live := false
var _since_redraw := 0.0

@onready var _tabs: TabBar = %Tabs
@onready var _bars: Control = %Bars


func _ready() -> void:
	# Same arcane kit as the synergies panel (Chronicle 2026-12-23).
	theme_type_variation = &"ArcanePanel"
	_tabs.theme_type_variation = &"ArcaneTabBar"
	_tabs.tab_changed.connect(func(_tab: int) -> void: _bars.queue_redraw())
	_bars.draw.connect(_draw_bars)


## Follows `meter` live (the Arena keeps filling it during the wave).
func track(meter: Dictionary) -> void:
	_meter = meter
	_live = true
	_bars.queue_redraw()


## Wave over: keep showing the final numbers.
func freeze() -> void:
	_live = false
	_bars.queue_redraw()


func _process(delta: float) -> void:
	if not _live or not is_visible_in_tree():
		return
	_since_redraw += delta
	if _since_redraw >= REDRAW_SECONDS:
		_since_redraw = 0.0
		_bars.queue_redraw()


func _draw_bars() -> void:
	var key := KEYS[_tabs.current_tab]
	var units := _meter.keys()
	units.sort_custom(func(a: MonsterInstance, b: MonsterInstance) -> bool: return _meter[a][key] > _meter[b][key])
	var font := get_theme_default_font()
	if units.is_empty():
		_bars.draw_string(font, Vector2(4, 18), "Numbers appear once the battle starts.", HORIZONTAL_ALIGNMENT_LEFT, _bars.size.x - 8, TextScale.size(12), Color("#9aa1b9"))
		return
	var top: float = maxf(_meter[units[0]][key], 1.0)
	var width := _bars.size.x
	# Rows grow with Settings › Display › Text size.
	var text_size := TextScale.size(11)
	var row_height := ROW_HEIGHT + text_size - 11
	for i in units.size():
		var y := i * row_height
		if y + row_height > _bars.size.y:
			break
		var unit: MonsterInstance = units[i]
		var value: float = _meter[unit][key]
		var icon_center := Vector2(ICON_SIZE / 2.0, y + row_height / 2.0)
		if unit.data.sprite:
			_bars.draw_texture_rect(unit.data.sprite, MonsterVisual.centered_rect(unit.data.sprite, Rect2(icon_center - Vector2.ONE * ICON_SIZE / 2.0, Vector2.ONE * ICON_SIZE)), false)
		else:
			MonsterVisual.draw_placeholder(_bars, unit.data, icon_center, ICON_SIZE / 30.0)
		var bar_x := ICON_SIZE + 6.0
		var bar_width := width - bar_x
		_bars.draw_string(font, Vector2(bar_x, y + text_size), unit.data.display_name, HORIZONTAL_ALIGNMENT_LEFT, bar_width - 50 * TextScale.factor, text_size, Color("#eef0f7"))
		_bars.draw_string(font, Vector2(bar_x, y + text_size), str(roundi(value)), HORIZONTAL_ALIGNMENT_RIGHT, bar_width, text_size, Color("#eef0f7"))
		# Inked track with a sunk inner shade; the fill has a light top edge.
		var track := Rect2(bar_x, y + text_size + 3, bar_width, 9)
		_bars.draw_rect(track, Color("#0e0b14"))
		_bars.draw_rect(track.grow(-1), Color("#231d3a"))
		var fill_w := floorf((bar_width - 2.0) * value / top)
		if fill_w > 0.0:
			var color: Color = BAR_COLORS[_tabs.current_tab]
			_bars.draw_rect(Rect2(bar_x + 1, track.position.y + 1, fill_w, 7), color)
			_bars.draw_rect(Rect2(bar_x + 1, track.position.y + 1, fill_w, 2), color.lightened(0.35))
			_bars.draw_rect(Rect2(bar_x + 1, track.position.y + 6, fill_w, 2), color.darkened(0.3))
