
extends Node2D

@export var slide_distance: float = 1000.0
@export var slide_duration: float = 1.0

@onready var dash_sfx: AudioStreamPlayer2D = $dash

var original_position: Vector2
var tween: Tween


func _ready() -> void:
	original_position = global_position
	global_position = original_position + Vector2(0, slide_distance)
	add_to_group("intro_sprites")


func slide_up() -> void:
	if tween and tween.is_running():
		tween.kill()

	dash_sfx.stop()
	dash_sfx.play()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		self,
		"global_position",
		original_position,
		slide_duration
	)

	await tween.finished
	dash_sfx.stop()


func slide_down() -> void:

	if tween and tween.is_running():
		tween.kill()

	dash_sfx.stop()
	dash_sfx.play()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)

	tween.tween_property(
		self,
		"global_position",
		original_position + Vector2(0, slide_distance),
		slide_duration
	)

	await tween.finished

	dash_sfx.stop()
