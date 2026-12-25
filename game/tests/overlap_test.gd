extends Playing
## Nothing in the world stands inside something else, hangs in the air or blocks a way, and nobody
## can walk or fly into a building. For the list with places run tools/world/check_world.py.


func _enter_tree() -> void:
	Kit.is_noting = true


func test_overlaps() -> void:
	var placed := Placed.new(_game)
	var since := Time.get_ticks_msec()
	var found := placed.look()
	for line in found:
		print("  ", line)
	print("  %d things looked at in %d ms" % [placed.count(), Time.get_ticks_msec() - since])
	_check(placed.count() > 1000, "everything was found (%d)" % placed.count())
	_check(found.is_empty(), "%d things are in each other's way" % found.size())
