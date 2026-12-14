extends Control

@export var heart_texture: Texture2D
@export var heart_size := Vector2(32, 32)
@export var spacing := 4.0
@export var screen_margin := Vector2(20, 20)

var current := 0
var maximum := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = screen_margin

	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("HealthUI: player not found")
		return

	player.health_changed.connect(_on_health_changed)
	_on_health_changed(player.health, player.max_health)


func _on_health_changed(new_current: int, new_max: int) -> void:
	current = new_current
	maximum = new_max
	print("Health: ", current, " / ", maximum)
	queue_redraw()


func _draw() -> void:
	if heart_texture == null:
		return

	for i in maximum:
		var pos := Vector2(i * (heart_size.x + spacing), 0)
		var color := Color.WHITE if i < current else Color(0.2, 0.2, 0.2, 0.6)
		draw_texture_rect(heart_texture, Rect2(pos, heart_size), false, color)
