class_name Offers
extends HBoxContainer
## What the player can do right here, as buttons at the bottom: ride up, sit down, pet the dog...
##
## Whoever has something to offer says so again in every physics step while it is possible:
## hud.offer("sit", "Sit down", _sit, 5). When it stops saying so, the button goes away by itself.
## The two with the highest rank are shown. The first one has the key
## "interact", the second "trick".

const KEYS: Array[String] = ["interact", "trick"]
const LASTS := 6  # physics steps without being offered again, then it is gone
const FINGER := Vector2(196.0, 72.0)


class Offer:
	var id: String
	var text: String
	var run: Callable
	var rank: int
	var until: int


class Choice:
	extends Button
	var cap := KeyCap.new()
	var words := Label.new()
	var id := ""

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_child(cap)
		row.add_child(words)
		add_child(row)

	func show_offer(offer: Offer, action: String, by_finger: bool) -> void:
		id = offer.id
		cap.action = action
		cap.refresh()
		words.text = offer.text
		var wide := (get_child(0) as Control).get_combined_minimum_size().x + 44.0
		custom_minimum_size = Vector2(wide, 50.0).max(FINGER if by_finger else Vector2.ZERO)
		# Fingers are read in touch.gd, where every one of them counts.
		mouse_filter = Control.MOUSE_FILTER_IGNORE if by_finger else Control.MOUSE_FILTER_STOP


var _offers := {}  # id: Offer
var _choices: Array[Choice] = []
var _clock := 0


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 14)
	for i in KEYS.size():
		var choice := Choice.new()
		choice.visible = false
		choice.pressed.connect(func() -> void: take(choice.id))
		add_child(choice)
		_choices.append(choice)


func offer(id: String, text: String, run: Callable, rank := 0) -> void:
	var one: Offer = _offers.get(id)
	if one == null:
		one = Offer.new()
		one.id = id
		_offers[id] = one
	one.text = text
	one.run = run
	one.rank = rank
	one.until = _clock + LASTS


## Is this button on the screen just now?
func shows(id: String) -> bool:
	return button_of(id) != null


## Does this button do something here just now?
func uses(action: String) -> bool:
	return visible and _choices[KEYS.find(action)].visible


func button_of(id: String) -> Button:
	for choice in _choices:
		if choice.id == id and choice.is_visible_in_tree():
			return choice
	return null


## The button under a finger, if any.
func button_at(where: Vector2) -> Button:
	for choice in _choices:
		if choice.is_visible_in_tree() and choice.get_global_rect().grow(12.0).has_point(where):
			return choice
	return null


## Do it. The offer is gone at once, so nothing happens twice.
func take(id: String) -> void:
	var one: Offer = _offers.get(id)
	if one == null:
		return
	_offers.erase(id)
	_arrange()
	Sfx.play("tap")
	one.run.call()


func _physics_process(_delta: float) -> void:
	_clock += 1
	for id: String in _offers.keys():
		if (_offers[id] as Offer).until < _clock:
			_offers.erase(id)
	_arrange()
	for i in _choices.size():
		if _choices[i].visible and Input.is_action_just_pressed(KEYS[i]):
			take(_choices[i].id)
			return


func _arrange() -> void:
	var best: Array[Offer] = []
	best.assign(_offers.values())
	if best.size() > 1:
		best.sort_custom(func(a: Offer, b: Offer) -> bool: return a.rank > b.rank)
	for i in _choices.size():
		_choices[i].visible = i < best.size()
		if i < best.size():
			_choices[i].show_offer(best[i], KEYS[i], Keys.device == Keys.Device.TOUCH)
	visible = not best.is_empty()
