class_name Pictures
extends Node
## Brings in the big surface pictures while the browser version already runs. Its package holds only
## tiny copies of them (tools/web_split.py). The page fetches the real ones beside everything else,
## and this node puts each one in place of its tiny copy, without anybody else having to know.

const CALM := 12  # pictures of the screen between two of them once the game can be seen
const GIVE_UP := 20000  # milliseconds; then the game starts with the tiny ones

static var _now: Pictures

var _page: JavaScriptObject
var _kept: Array[Texture] = []  # so they are still there when the game looks for them
var _wait := 0
var _in_view := false


static func begin(tree: SceneTree) -> void:
	if OS.has_feature("web") and _now == null:
		_now = Pictures.new()
		_now.process_mode = PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_now)


## Waits until the first good pictures are in place, but not for ever.
static func first_ones() -> void:
	if _now == null:
		return
	var since := Time.get_ticks_msec()
	while _now._page and _now._page.gamePicturesMissing() > 0:
		if Time.get_ticks_msec() - since > GIVE_UP:
			break
		await _now.get_tree().process_frame
	_now._kept.clear()
	_now._in_view = true


func _ready() -> void:
	_page = JavaScriptBridge.get_interface("window")


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	_wait = CALM if _in_view else 1
	var news: Variant = _page.gameNextPicture()
	if news == null:
		return
	# Where the game looks for it, and where the page has put it.
	var parts := str(news).split("\n")
	var texture := load(parts[0]) as Texture
	if texture is CompressedTexture2D:
		(texture as CompressedTexture2D).load(parts[1])
	elif texture is CompressedTextureLayered:
		(texture as CompressedTextureLayered).load(parts[1])
	DirAccess.remove_absolute(parts[1])
	if not _in_view:
		_kept.append(texture)
