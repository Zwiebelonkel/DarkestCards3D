extends TextureRect
## Display one frame of the card artwork, never the complete sprite sheet.

var frame_count := 1
var frame_columns := 1
var frame_fps := 8.0
var current_frame := 0
var _elapsed := 0.0
var _atlas: AtlasTexture
var _frame_size := Vector2.ZERO


func configure(source: Texture2D, card: Dictionary) -> void:
	frame_count = maxi(int(card.get("frame_count", 1)), 1)
	frame_columns = maxi(int(card.get("frame_columns", frame_count)), 1)
	var rows := maxi(int(card.get("frame_rows", 1)), 1)
	frame_count = mini(frame_count, frame_columns * rows)
	frame_fps = maxf(float(card.get("frame_fps", 8.0)), 0.1)
	if frame_columns > 1 or rows > 1:
		_atlas = AtlasTexture.new()
		_atlas.atlas = source
		_frame_size = source.get_size() / Vector2(frame_columns, rows)
		_atlas.region = Rect2(Vector2.ZERO, _frame_size)
		texture = _atlas
	else:
		texture = source
	set_process(frame_count > 1)


func _process(delta: float) -> void:
	if _atlas == null or frame_count <= 1:
		return
	_elapsed += delta
	current_frame = int(floor(_elapsed * frame_fps)) % frame_count
	var cell := Vector2(current_frame % frame_columns, current_frame / frame_columns)
	_atlas.region = Rect2(cell * _frame_size, _frame_size)
