
extends CharacterBody2D

signal health_changed(current: int, max_value: int)
signal died

const HEALTH_CAP := 10

@export var speed := 460.0
@export var acceleration := 3000.0
@export var turn_acceleration := 4500.0
@export var friction := 3500.0

@export var dash_speed := 1100.0
@export var dash_duration := 0.1
@export var dash_exit_multiplier := 1.0
@export var max_dashes := 1
@export var dash_recharge := 0.8
@export var dash_gap := 0.06
@export var afterimage_spacing := 0.02

@export var jump_force := 480.0
@export var gravity := 1800.0
@export var fall_multiplier := 1.5
@export var jump_cut := 0.45

@export var buffer_time := 0.12

@export_range(1, 10) var max_health := 10
@export var invincible_time := 0.5
@export var hit_knockback := 800.0
@export var hit_stun := 0.15

@export_group("Damage Screen Shake")
@export var damage_shake_strength := 12.0

@export var death_launch := 420.0
@export var death_knockback := 260.0
@export var bounce_restitution := 0.45
@export var min_bounce_speed := 90.0
@export var ground_friction := 900.0
@export var air_friction := 120.0

@export_group("Screen Wrapping")
@export var wrap_enabled := true

const WALK_FREQ := 18.0
const WALK_BOB := 3.0
const WALK_ROTATION := 0.08
const AFTERIMAGE_ALPHA := 0.4
const AFTERIMAGE_SCALE := Vector2(0.9, 0.9)

var dashing := false
var dash_timer := 0.0
var gap_timer := 0.0
var recharge_timer := 0.0
var dashes := 0
var dash_dir := Vector2.RIGHT
var afterimage_timer := 0.0

var jumping := false
var jump_height := 0.0
var jump_velocity := 0.0

var dash_buffer := 0.0
var jump_buffer := 0.0
var walk_time := 0.0

var health := 0
var dead := false
var invincible_timer := 0.0
var stun_timer := 0.0
var death_vel := 0.0
var death_rot_target := 0.0
var hit_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var walk_sound: AudioStreamPlayer2D = $walk
@onready var dash_sound: AudioStreamPlayer2D = $dash
@onready var damage_sound: AudioStreamPlayer2D = $damage
@onready var game_over_sound: AudioStreamPlayer2D = $"game over"

var base_sprite_position: Vector2


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	base_sprite_position = sprite.position
	dashes = max_dashes

	max_health = mini(max_health, HEALTH_CAP)
	health = max_health
	health_changed.emit(health, max_health)

	walk_sound.stop()
	dash_sound.stop()
	damage_sound.stop()
	game_over_sound.stop()


func _physics_process(delta: float) -> void:
	if dead:
		_handle_death(delta)
		return

	invincible_timer -= delta
	stun_timer -= delta

	var input_dir := Input.get_vector(
		"move_left", "move_right",
		"move_up", "move_down"
	)

	if input_dir != Vector2.ZERO:
		dash_dir = input_dir.normalized() if not dashing else dash_dir

	_update_timers(delta)
	_handle_dash(delta, input_dir)
	_handle_movement(delta, input_dir)

	move_and_slide()

	if wrap_enabled:
		_wrap_screen()

	_handle_jump(delta)
	_update_visuals(delta, input_dir)
	_update_movement_audio(input_dir)


# AUDIO

func _update_movement_audio(input_dir: Vector2) -> void:
	if dead:
		walk_sound.stop()
		return

	var should_play_walk := (
		input_dir != Vector2.ZERO
		and not dashing
		and not jumping
		and velocity.length() > 20.0
	)

	if should_play_walk:
		if not walk_sound.playing:
			walk_sound.play()
	else:
		if walk_sound.playing:
			walk_sound.stop()


# SCREEN WRAPPING

func _wrap_screen() -> void:
	var viewport_size := get_viewport_rect().size
	var canvas_transform := get_viewport().get_canvas_transform()

	var texture := sprite.sprite_frames.get_frame_texture(
		sprite.animation,
		sprite.frame
	)

	if texture == null:
		return

	var sprite_size := texture.get_size()

	var local_rect := Rect2(
		-sprite_size / 2.0 + sprite.offset,
		sprite_size
	) if sprite.centered else Rect2(sprite.offset, sprite_size)

	var sprite_rect: Rect2 = (
		sprite.get_global_transform_with_canvas() * local_rect
	)

	var screen_delta := Vector2.ZERO

	if sprite_rect.position.x >= viewport_size.x:
		screen_delta.x = -viewport_size.x - sprite_rect.size.x

	elif sprite_rect.end.x <= 0.0:
		screen_delta.x = viewport_size.x + sprite_rect.size.x

	if sprite_rect.position.y >= viewport_size.y:
		screen_delta.y = -viewport_size.y - sprite_rect.size.y

	elif sprite_rect.end.y <= 0.0:
		screen_delta.y = viewport_size.y + sprite_rect.size.y

	if screen_delta != Vector2.ZERO:
		global_position += canvas_transform.affine_inverse().basis_xform(screen_delta)


# HEALTH SYSTEM

func take_damage(amount: int = 1, from_position := Vector2.INF) -> void:
	if dead or invincible_timer > 0.0:
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)

	if health <= 0:
		_die(from_position)
	else:
		damage_sound.play()
		invincible_timer = invincible_time
		_shake_camera()
		_hit_flash()
		_apply_knockback(from_position)


func _shake_camera() -> void:
	var camera := get_viewport().get_camera_2d()

	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(damage_shake_strength)


func _get_knockback_dir(from_position: Vector2) -> Vector2:
	if from_position == Vector2.INF or _is_touching_flower():
		return Vector2.RIGHT if sprite.flip_h else Vector2.LEFT

	return Vector2.LEFT if from_position.x > global_position.x else Vector2.RIGHT


func _is_touching_flower() -> bool:
	for flower in get_tree().get_nodes_in_group("flower"):
		var areas := flower.find_children("*", "Area2D", true, false)

		if flower is Area2D:
			areas.append(flower)

		for area: Area2D in areas:
			if area.overlaps_body(self):
				return true

	return false


func _apply_knockback(from_position := Vector2.INF) -> void:
	dashing = false
	gap_timer = dash_gap
	velocity = _get_knockback_dir(from_position) * hit_knockback
	stun_timer = hit_stun


func _hit_flash() -> void:
	if hit_tween:
		hit_tween.kill()

	hit_tween = create_tween()

	for i in 3:
		hit_tween.tween_property(
			sprite, "modulate", Color(1, 0.3, 0.3, 0.6), 0.04
		)
		hit_tween.tween_property(
			sprite, "modulate", Color.WHITE, 0.04
		)


func _die(from_position := Vector2.INF) -> void:
	dead = true
	dashing = false
	jumping = false

	walk_sound.stop()
	dash_sound.stop()
	damage_sound.stop()
	game_over_sound.play()

	if hit_tween:
		hit_tween.kill()

	sprite.modulate = Color.WHITE
	sprite.rotation = 0.0
	sprite.stop()

	var away := _get_knockback_dir(from_position)

	velocity = away * death_knockback
	death_vel = death_launch

	death_rot_target = (PI / 2.0) * (
		1.0 if away.x >= 0.0 else -1.0
	)

	died.emit()


func _handle_death(delta: float) -> void:
	death_vel -= gravity * delta
	jump_height += death_vel * delta

	var on_ground := false

	if jump_height <= 0.0:
		jump_height = 0.0
		on_ground = true

		if absf(death_vel) > min_bounce_speed:
			death_vel = -death_vel * bounce_restitution
			velocity *= 0.7
		else:
			death_vel = 0.0

	var fr := ground_friction if on_ground else air_friction

	velocity = velocity.move_toward(Vector2.ZERO, fr * delta)

	move_and_slide()

	sprite.rotation = lerp_angle(
		sprite.rotation,
		death_rot_target,
		1.0 - exp(-10.0 * delta)
	)

	sprite.position.y = base_sprite_position.y - jump_height


# TIMERS

func _update_timers(delta: float) -> void:
	dash_buffer -= delta
	jump_buffer -= delta
	gap_timer -= delta

	if Input.is_action_just_pressed("dash"):
		dash_buffer = buffer_time

	if Input.is_action_just_pressed("jump"):
		jump_buffer = buffer_time

	if dashes < max_dashes:
		recharge_timer -= delta

		if recharge_timer <= 0.0:
			dashes += 1
			recharge_timer = dash_recharge


# DASH

func _handle_dash(delta: float, input_dir: Vector2) -> void:
	if dash_buffer > 0.0 and not dashing and dashes > 0 and gap_timer <= 0.0 and stun_timer <= 0.0:
		if input_dir != Vector2.ZERO:
			dash_dir = input_dir.normalized()

		if dashes == max_dashes:
			recharge_timer = dash_recharge

		dashes -= 1
		dash_buffer = 0.0
		dashing = true
		dash_timer = dash_duration
		afterimage_timer = 0.0

		walk_sound.stop()
		dash_sound.play()

	if not dashing:
		return

	afterimage_timer -= delta

	if afterimage_timer <= 0.0:
		afterimage_timer = afterimage_spacing
		spawn_afterimage()


# MOVEMENT

func _handle_movement(delta: float, input_dir: Vector2) -> void:
	if dashing:
		velocity = dash_dir * dash_speed
		dash_timer -= delta

		if dash_timer <= 0.0:
			dashing = false
			gap_timer = dash_gap
			velocity = dash_dir * speed * dash_exit_multiplier

	elif stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	elif input_dir != Vector2.ZERO:
		var rate := turn_acceleration if velocity.dot(input_dir) < 0.0 else acceleration
		velocity = velocity.move_toward(input_dir * speed, rate * delta)

	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


# JUMP

func _handle_jump(delta: float) -> void:
	if jump_buffer > 0.0 and not jumping:
		jumping = true
		jump_velocity = jump_force
		jump_buffer = 0.0

	if not jumping:
		return

	if Input.is_action_just_released("jump") and jump_velocity > 0.0:
		jump_velocity *= jump_cut

	var g := gravity if jump_velocity > 0.0 else gravity * fall_multiplier

	jump_velocity -= g * delta
	jump_height += jump_velocity * delta

	if jump_height <= 0.0:
		jump_height = 0.0
		jumping = false


# VISUALS

func _update_visuals(delta: float, input_dir: Vector2) -> void:
	var facing_x := dash_dir.x if dashing else input_dir.x

	if facing_x != 0.0:
		sprite.flip_h = facing_x < 0.0

	var target_rotation := 0.0
	var bob := 0.0

	if dashing:
		target_rotation = dash_dir.y * 0.18

	elif not jumping and input_dir != Vector2.ZERO:
		walk_time += delta * WALK_FREQ
		target_rotation = sin(walk_time) * WALK_ROTATION
		bob = absf(sin(walk_time)) * WALK_BOB

	else:
		walk_time = 0.0

	sprite.rotation = lerpf(
		sprite.rotation,
		target_rotation,
		1.0 - exp(-20.0 * delta)
	)

	sprite.position.y = base_sprite_position.y - jump_height - bob

	var anim := "run" if velocity.length() > 20.0 else "idle"

	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


# AFTERIMAGE

func spawn_afterimage() -> void:
	var ghost := AnimatedSprite2D.new()

	ghost.sprite_frames = sprite.sprite_frames
	ghost.animation = sprite.animation
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.offset = sprite.offset
	ghost.centered = sprite.centered
	ghost.texture_filter = sprite.texture_filter

	get_parent().add_child(ghost)
	get_parent().move_child(ghost, get_index())

	ghost.global_transform = sprite.global_transform
	ghost.scale *= AFTERIMAGE_SCALE
	ghost.z_index = z_index + sprite.z_index
	ghost.modulate = Color(1, 1, 1, AFTERIMAGE_ALPHA)

	var tween := ghost.create_tween()

	tween.tween_property(ghost, "modulate:a", 0.0, 0.16)
	tween.tween_callback(ghost.queue_free)


func get_gun_anchor() -> Vector2:
	return sprite.global_position


func gain_wave_health() -> void:
	max_health = mini(max_health + 1, HEALTH_CAP)
	health = mini(health + 1, max_health)

	health_changed.emit(health, max_health)


func set_gameplay_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	set_process_input(enabled)
	set_process_unhandled_input(enabled)

	if not enabled:
		velocity = Vector2.ZERO
		walk_sound.stop()
		dash_sound.stop()
