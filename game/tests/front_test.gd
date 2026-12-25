extends Playing
## Title, menus, hints and buttons: in windows of every shape, and with keyboard, pad, mouse and
## fingers.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(2560, 1080),
	Vector2i(844, 390),
	Vector2i(390, 844),
	Vector2i(1024, 768),
	Vector2i(360, 640),
]
const FINGER := 40.0  # dots on the smallest phones that a fingertip needs


func _resize(to: Vector2i) -> void:
	get_window().size = to
	Page.fit(get_window())
	for i in 3:
		await get_tree().process_frame


## Dots of the window for each unit things are measured in.
func _scale() -> float:
	return get_viewport().get_final_transform().get_scale().x


func _buttons(under: Node) -> Array[Button]:
	var found: Array[Button] = []
	for button: Button in under.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			found.append(button)
	return found


func _check_page(what: String, by_finger: bool) -> void:
	var menu := _game.menu
	var screen := get_viewport().get_visible_rect()
	var all := _buttons(menu)
	_check(all.size() > 0, "%s has buttons" % what)
	for button in all:
		var box := button.get_global_rect()
		var inside: ScrollContainer = menu._sheet._room if menu._sheet.visible else null
		if inside == null or not inside.is_ancestor_of(button):
			_check(screen.encloses(box), "%s: %s is on the screen" % [what, button.name])
		else:
			var room := inside.get_global_rect()
			var fits := box.position.x > room.position.x - 1.0 and box.end.x < room.end.x + 1.0
			_check(fits, "%s: %s is not cut off (%s in %s)" % [what, button.name, box, room])
		if by_finger:
			var small := minf(box.size.x, box.size.y) * _scale()
			_check(small >= FINGER, "%s: %s is %.0f dots" % [what, button.name, small])
		for other in all:
			if other != button and other.get_parent() == button.get_parent():
				var cut := box.grow(-1.0).intersects(other.get_global_rect())
				_check(not cut, "%s: %s and %s" % [what, button.name, other.name])
	if menu._sheet.visible:
		var box := menu._sheet.get_global_rect()
		_check(screen.encloses(box), "%s: the sheet fits (%s in %s)" % [what, box, screen])


func _press_key(code: Key) -> void:
	for is_down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = is_down
		Input.parse_input_event(key)
		await get_tree().process_frame
		await get_tree().process_frame


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var push := InputEventJoypadButton.new()
		push.button_index = button
		push.pressed = is_down
		Input.parse_input_event(push)
		await get_tree().process_frame
		await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


## Back to the title, as after starting the game.
func _show_title() -> void:
	_game.menu.close()
	_rider.set_physics_process(false)
	_game.menu.show_title()
	await get_tree().process_frame


func _back_to_play() -> void:
	_game.menu.on_title = false
	_game.menu.close()
	_rider.set_physics_process(true)
	Keys.device = Keys.Device.KEYBOARD


func test_front_every_window_shape() -> void:
	var before := get_window().size
	var menu := _game.menu
	for size in SIZES:
		await _resize(size)
		_check(get_window().size == size, "the window is %s" % size)
		for by_finger: bool in [false, true]:
			Keys.device = Keys.Device.TOUCH if by_finger else Keys.Device.KEYBOARD
			Page.is_handheld = by_finger
			Page.fit(get_window())
			var where := "%dx%d%s" % [size.x, size.y, " by finger" if by_finger else ""]
			await _show_title()
			_check_page("title " + where, by_finger)
			var title := menu._name.get_global_rect()
			_check(title.position.x >= 0.0, "the name fits on %s (%s)" % [where, title])
			var is_free := title.end.y < menu._go.get_global_rect().position.y
			_check(is_free, "the name is above the button on %s" % where)
			menu.on_title = false
			Journey.reach("lake")
			menu.open()
			await get_tree().process_frame
			_check_page("pause " + where, by_finger)
			for page: Callable in [
				menu._open_settings,
				menu._open_gear,
				menu._on_again,
				menu._open.bind("Controls", ControlsPage.new())
			]:
				page.call()
				for i in 3:
					await get_tree().process_frame
				_check_page("%s %s" % [menu._sheet._title.text, where], by_finger)
				menu._sheet.close()
			menu.close()
	_back_to_play()
	Page.is_handheld = false
	await _resize(before)


func test_front_keys_reach_everything() -> void:
	Keys.device = Keys.Device.KEYBOARD
	var menu := _game.menu
	Journey.reach("lake")
	await _tap("pause")
	_check(menu.visible and get_tree().paused, "Escape opens the menu")
	_check(_focus() == menu._go, "Continue has the focus")
	await _press_key(KEY_DOWN)
	var seen := {}
	for i in 12:
		if _focus():
			seen[_focus().name] = true
		await _press_key(KEY_RIGHT)
	for i in 12:
		if _focus():
			seen[_focus().name] = true
		await _press_key(KEY_LEFT)
	for entry in _buttons(menu._entries):
		_check(entry.name in seen, "the arrow keys reach %s" % entry.name)
	await _press_key(KEY_UP)
	_check(_focus() == menu._go, "and lead back to the big button")
	var settings := menu._entries.get_node("Sliders") as Button
	settings.grab_focus()
	await _press_key(KEY_ENTER)
	_check(menu._sheet.visible, "Enter opens the settings")
	_check(menu._sheet.is_ancestor_of(_focus()), "the focus is on the sheet")
	var was: bool = Journey.settings.sound
	await _press_key(KEY_ENTER)
	_check(Journey.settings.sound != was, "Enter switches the sounds")
	await _press_key(KEY_ENTER)
	for i in 16:
		await _press_key(KEY_DOWN)
		_check(_focus() != null and menu._sheet.is_ancestor_of(_focus()), "the focus stays there")
	await _press_key(KEY_ESCAPE)
	_check(not menu._sheet.visible and menu.visible, "Escape closes only the sheet")
	_check(_focus() == settings, "the focus is back where it was")
	await _press_key(KEY_ESCAPE)
	_check(not menu.visible and not get_tree().paused, "and then the menu")


func test_front_pad_does_it_all() -> void:
	await _press_pad(JOY_BUTTON_START)
	var menu := _game.menu
	_check(menu.visible and Keys.device == Keys.Device.PAD, "Start opens the menu")
	_check(_focus() == menu._go, "with the focus on the big button")
	await _press_pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focus() is Entry, "the cross goes down to the entries")
	(menu._entries.get_node("Pad") as Button).grab_focus()
	await _press_pad(JOY_BUTTON_A)
	_check(menu._sheet.visible, "A opens the controls")
	await _press_pad(JOY_BUTTON_B)
	_check(not menu._sheet.visible, "B goes back")
	await _press_pad(JOY_BUTTON_B)
	_check(not menu.visible, "and on to the game")
	_game._on_pad_changed(Keys.pad, false)
	_check(menu.visible, "a pad that falls asleep pauses the game")
	menu.close()
	Keys.device = Keys.Device.KEYBOARD
	_game._on_pad_changed(Keys.pad, false)
	_check(not menu.visible, "but not while somebody plays with the keyboard")


func test_front_pads_have_their_own_names() -> void:
	for pair: Array in [
		["Xbox Series Controller", "A", "Y"],
		["DualSense Wireless Controller", "cross", "triangle"],
		["Wireless Controller", "cross", "triangle"],
		["Nintendo Switch Pro Controller", "B", "X"],
		["Some Old Pad", "A", "Y"],
	]:
		Keys.brand = Keys.brand_of(pair[0])
		_check(Keys.of("jump", Keys.Device.PAD) == pair[1], "%s jumps with %s" % [pair[0], pair[1]])
		_check(Keys.of("interact", Keys.Device.PAD) == pair[2], "%s: interact" % pair[0])
	Keys.brand = Keys.Brand.XBOX
	Keys.device = Keys.Device.KEYBOARD
	var old := InputEventJoypadMotion.new()
	old.axis = JOY_AXIS_LEFT_X
	old.axis_value = 0.32
	Keys.notice(old)
	_check(Keys.device == Keys.Device.KEYBOARD, "an old stick that does not rest is not heard")


func test_front_mouse_and_finger() -> void:
	var menu := _game.menu
	menu.open()
	await get_tree().process_frame
	var at := get_viewport().get_final_transform() * menu._go.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		click.position = at
		Input.parse_input_event(click)
		await get_tree().process_frame
		await get_tree().process_frame
	_check(not menu.visible, "a click goes on with the game")
	await _finger(0, Vector2(300, 400), true)
	await _finger(0, Vector2(300, 400), false)
	_check(_game.touch.visible, "a finger brings out the touch buttons")
	var knob: TouchControls.Knob = _game.touch._knobs[4]
	await _finger(1, knob.at, true)
	await _finger(1, knob.at, false)
	_check(menu.visible, "a finger on the sign for pause opens the menu")
	_check(not _game.touch.visible, "and the touch buttons are out of the way")
	await _finger(2, menu._go.get_global_rect().get_center(), true)
	await _finger(2, menu._go.get_global_rect().get_center(), false)
	await _wait(0.1)
	_check(not menu.visible, "a finger goes on with the game")
	await _press_key(KEY_X)
	_check(not _game.touch.visible, "a key takes the touch buttons away again")


func test_front_first_finger_after_the_title() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	Keys.device = Keys.Device.TOUCH
	await _show_title()
	var flight: TitleFlight = _game._flight
	flight._to = null
	flight.begin("highdeck", _game.camera)
	await _finger(0, _game.menu._go.get_global_rect().get_center(), true)
	await _finger(0, _game.menu._go.get_global_rect().get_center(), false)
	_check(_rider.is_physics_processing(), "the big button starts the game")
	var from := _flat()
	await _finger(1, Vector2(256, 432), true)
	await _slide(1, Vector2(256, 432), Vector2(358, 432), 0.3)
	var made_up := InputEventMouseMotion.new()  # browsers do that when the page changes its size
	made_up.relative = Vector2(200, 90)
	Input.parse_input_event(made_up)
	await _wait(1.4)
	_check(_game.touch.visible, "a mouse that nobody moved does not take the stick away")
	await _finger(1, Vector2(358, 432), false)
	var far := _flat().distance_to(from)
	_check(far > 1.0, "and the first thumb already moves the player (%.1f m)" % far)
	Keys.device = Keys.Device.KEYBOARD


func test_front_touch_buttons_only_when_useful() -> void:
	Keys.device = Keys.Device.TOUCH
	_put(Vector2(-60, 770), Vector2(-60, 700))
	await _wait(0.6)
	var trick: TouchControls.Knob = _game.touch._knobs[1]
	_check(_rider.state == Rider.State.WALK and trick.seen == 0.0, "no tricks on foot")
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 14.0)
	await _wait(0.6)
	_check(trick.seen == 1.0, "but on skis")
	Keys.device = Keys.Device.KEYBOARD


func test_front_leaving_pauses() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	_game.is_ready = true
	_game._take_a_break()
	_check(_game.menu.visible and get_tree().paused, "the game waits when nobody looks")
	_game.menu.close()
	_game._open_map()
	_game._take_a_break()
	_check(not _game.menu.visible, "but stays on the map when that is open")
	_game.map.close()


func test_front_offers_take_turns() -> void:
	var offers := _game.hud.offers
	var done: Array[String] = []
	_put(Vector2(-690, 60), Vector2(-690, 70))
	for i in 5:
		for plan: Array in [["pet", 1], ["sit", 5], ["wave", 0]]:
			_game.hud.offer(plan[0], plan[0], done.append.bind(plan[0]), plan[1])
		await get_tree().physics_frame
	_check(offers.shows("sit") and offers.shows("pet"), "the two best offers are there")
	_check(not offers.shows("wave"), "and no more than two")
	_check(offers._choices[0].id == "sit", "the best one comes first")
	await _tap("interact")
	_check(done == ["sit"], "the key takes the first one, once (%s)" % [done])
	await _wait(0.3)
	_check(not offers.visible, "what is not offered any more goes away")


func test_front_hints_teach_one_thing() -> void:
	Journey.learned.clear()
	_put(Vector2(-60, 770), Vector2(-60, 700))
	await _wait(1.0)
	var hud := _game.hud
	_check(hud._hint.modulate.a > 0.9 and hud._hint_id == "walk", "first it says how to move")
	Input.action_press("move_up")
	await _wait(4.0)
	_let_go()
	_check("walk" in Journey.learned, "walking a bit teaches that")
	_check(hud._hint_id != "walk", "and the next thing comes")


func test_front_quality_can_be_chosen() -> void:
	var quality: Quality = _game.get_node("Quality")
	var before := quality.level
	Journey.settings.quality = 3
	_game.apply_settings()
	_check(quality.level == 3, "the simplest picture on demand")
	for i in 4:
		quality._judge(Vector3(0.004, 0.004, 0.0))
	_check(quality.level == 3, "and it stays that way")
	Journey.settings.quality = -1
	quality.level = before
	_game.apply_settings()


func test_front_quality_adapts_gently() -> void:
	var quality := Quality.new()
	var real: Quality = _game.get_node("Quality")
	for part: String in ["blur", "weather", "scenery", "land", "forest", "crowd"]:
		quality.set(part, real.get(part))
	add_child(quality)
	quality.level = 1
	quality._best = 0
	quality._judge(Vector3(0.026, 0.026, 0.0))
	_check(quality.level == 1 and quality._sharp < 1.0, "first only a little less sharp")
	for i in 3:
		quality._judge(Vector3(0.026, 0.026, 0.0))
	_check(quality.level == 2, "then a simpler picture (%d)" % quality.level)
	quality._judge(Vector3(0.0334, 0.0334, 0.0))
	_check(quality.level == 2 and quality._aim > 0.03, "an even 30 is good enough")
	quality._judge(Vector3(0.09, 0.09, 0.0))
	_check(quality.level == Quality.LAST, "much too slow: the simplest one")
	quality._aim = Quality.FULL_PACE
	quality._sharp = Quality.SOFTEST
	for i in 4:
		quality._judge(Vector3(0.0225, 0.0167, 0.3))
	_check(quality._aim > 0.03, "a mixture of 60 and 30 becomes an even 30")
	Engine.max_fps = 0
	for i in 40:
		quality._judge(Vector3(0.0333, 0.0333, 0.0))
	_check(quality.level == 2, "which leaves room for shadows again (%d)" % quality.level)
	quality.queue_free()
	real.apply()


func test_front_title_leads_down_to_the_player() -> void:
	var flight: TitleFlight = _game._flight
	flight._to = null
	flight.begin("highdeck", _game.camera)
	_check(flight.is_current(), "the title has a view of its own")
	for flag: Dictionary in Land.places.flags:
		flight._choose(flag.id)
		var lowest := INF
		for part: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			flight._time = part * TitleFlight.LASTS * 0.94
			flight._process(0.0)
			var at := flight.global_position
			lowest = minf(lowest, at.y - _land.height_at(at.x, at.z))
		_check(lowest > 20.0, "above the ground around %s (%.0f m)" % [flag.name, lowest])
	flight._choose("highdeck")
	flight._process(0.0)
	flight.lead_to(_game.camera)
	await _wait(TitleFlight.DOWN + 0.5)
	_check(_game.camera.is_current(), "and ends behind the player")
