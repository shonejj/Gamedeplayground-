class_name Entry
extends Button
## A quiet entry of the menu: a round sign with one word below it.

const DISC := 68.0
const WIDE := 118.0
const HIGH := 112.0
const INK := Color(0.09, 0.16, 0.29)

var sign_name := ""
var words := ""
var _warm := 0.0


static func make(sign_id: String, text: String, run: Callable) -> Entry:
	var made := Entry.new()
	made.sign_name = sign_id
	made.words = text
	made.name = sign_id.capitalize()
	made.pressed.connect(run)
	return made


func _ready() -> void:
	theme_type_variation = &"Quiet"
	custom_minimum_size = Vector2(WIDE, HIGH)
	tooltip_text = words
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _process(delta: float) -> void:
	var want := 1.0 if is_hovered() or is_pressed() or has_focus(true) else 0.0
	if want != _warm:
		_warm = move_toward(_warm, want, delta * 8.0)
		queue_redraw()


func _draw() -> void:
	var middle := Vector2(size.x / 2.0, DISC / 2.0 + 6.0)
	var wide := DISC * (1.0 + 0.06 * _warm)
	var ground := Color(INK, 0.5).lerp(Color(0.97, 0.985, 1.0, 0.97), _warm)
	Icons.paint(self, "disc", middle, wide, ground)
	if has_focus(true):
		Icons.paint(self, "ring", middle, wide + 12.0, Color.WHITE)
	Icons.paint(self, sign_name, middle, DISC * 0.5, Color.WHITE.lerp(INK, _warm))
	var font := get_theme_default_font()
	var far := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := Vector2((size.x - far) / 2.0, DISC + 34.0)
	draw_string_outline(
		font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Color(0.07, 0.12, 0.25, 0.8)
	)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
