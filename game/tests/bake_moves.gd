extends Node
## Works out the crowd's movements and writes them to world/moves.bin. Run it after changing Moves:
##   godot --headless --path game res://tests/bake_moves.tscn


func _ready() -> void:
	var file := FileAccess.open("res://mountain/world/moves.bin", FileAccess.WRITE)
	file.store_buffer(rows().compress(FileAccess.COMPRESSION_GZIP))
	print("moves.bin: %d bytes" % file.get_length())
	get_tree().quit()


## Small numbers (16 bits each) are exact enough and take half the space.
static func rows() -> PackedByteArray:
	var data := Moves.all_rows()
	var width := Figure.COUNT * 3
	var picture := Image.create_from_data(
		width, data.size() / 4 / width, false, Image.FORMAT_RGBAF, data.to_byte_array()
	)
	picture.convert(Image.FORMAT_RGBAH)
	return picture.get_data()
