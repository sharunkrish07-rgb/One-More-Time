
extends AnimatedSprite2D

@export_group("References")
@export var dialogue_label: Label
@export var box: Node2D
@export var next_sprite: Node2D
@export var left_sprite: Node2D
@export var game_scene: PackedScene

@export_group("Audio")
@export var dash_sfx: AudioStreamPlayer2D
@export var transition_sfx: AudioStreamPlayer2D

@export_group("Player Movement")
@export var move_speed: float = 200.0
@export var slow_speed: float = 65.0

@export_group("Final Cinematic")
@export var sprite_move_distance: float = 80.0
@export var sprite_move_duration: float = 0.5
@export var zoom_duration: float = 2.0
@export var zoom_scale: float = 100.0
@export var left_slide_distance: float = 1200.0
@export var left_slide_duration: float = 2.0

@onready var walk_sfx: AudioStreamPlayer2D = $walk

var stage := 0
var stand_timer := 1.0

var next_sprite_original_position: Vector2
var next_sprite_original_scale: Vector2

var left_sprite_original_position: Vector2


func _ready() -> void:
	play("default")

	if next_sprite:
		next_sprite_original_position = next_sprite.position
		next_sprite_original_scale = next_sprite.scale
		next_sprite.show()

	if left_sprite:
		left_sprite_original_position = left_sprite.position
		left_sprite.position.x -= left_slide_distance


func _process(delta: float) -> void:
	var is_walking := false

	# Stage 1: Walk normally until X = 700
	if stage == 0:
		global_position.x = move_toward(
			global_position.x, 700.0, move_speed * delta
		)

		is_walking = global_position.x < 700.0

		if global_position.x >= 700.0:
			global_position.x = 700.0
			stop()
			stage = 1

	# Stage 2: Stand for 1 second
	elif stage == 1:
		stand_timer -= delta

		if stand_timer <= 0:
			play("default")
			stage = 2

	# Stage 3: Slowly approach the machine
	elif stage == 2:
		global_position.x = move_toward(
			global_position.x, 828.0, slow_speed * delta
		)

		is_walking = global_position.x < 828.0

		if global_position.x >= 828.0:
			global_position.x = 828.0
			stop()
			stage = 3
			set_process(false)

			walk_sfx.stop()

			await start_intro_sequence()

	# Walking sound
	if is_walking:
		if not walk_sfx.playing:
			walk_sfx.play()
	else:
		walk_sfx.stop()


func start_intro_sequence() -> void:

	# Slide intro sprites up
	get_tree().call_group("intro_sprites", "slide_up")

	await get_tree().create_timer(2.0).timeout

	# Play dialogue
	await dialogue_label.play_dialogue()

	# Wait 2 seconds
	await get_tree().create_timer(2.0).timeout

	# Hide dialogue
	dialogue_label.hide()

	# Slide Box down
	if is_instance_valid(box):
		await box.slide_down()

	# Start final cinematic
	await play_next_sprite_sequence()

	stop_intro()


func play_next_sprite_sequence() -> void:

	if not is_instance_valid(next_sprite):
		return

	if not is_instance_valid(left_sprite):
		return

	# Move second sprite down slightly
	if is_instance_valid(dash_sfx):
		dash_sfx.play()

	var move_tween = create_tween()
	move_tween.set_trans(Tween.TRANS_CUBIC)
	move_tween.set_ease(Tween.EASE_OUT)

	move_tween.tween_property(
		next_sprite,
		"position:y",
		next_sprite_original_position.y + sprite_move_distance,
		sprite_move_duration
	)

	await move_tween.finished

	if is_instance_valid(dash_sfx):
		dash_sfx.stop()

	# Wait 1 second
	await get_tree().create_timer(1.0).timeout

	# Run both animations simultaneously
	var cinematic_tween = create_tween()
	cinematic_tween.set_parallel(true)

	# Zoom second sprite
	cinematic_tween.tween_property(
		next_sprite,
		"scale",
		next_sprite_original_scale * zoom_scale,
		zoom_duration
	).set_trans(Tween.TRANS_LINEAR)

	# Play transition sound as left sprite starts sliding
	if is_instance_valid(transition_sfx):
		transition_sfx.play()

	# Slide third sprite from left to original position
	cinematic_tween.tween_property(
		left_sprite,
		"position",
		left_sprite_original_position,
		left_slide_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await cinematic_tween.finished

	# Change scene
	if game_scene:
		get_tree().change_scene_to_packed(game_scene)


func stop_intro() -> void:
	set_process(false)
	walk_sfx.stop()
	stop()
