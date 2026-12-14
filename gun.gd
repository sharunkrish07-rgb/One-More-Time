
extends Node2D

const HOLD_OFFSET := Vector2(3, 4)
const HOLD_DISTANCE := 4.0
const SHELL = preload("res://shell.tscn")

@export var bullet_scene: PackedScene
@export var fire_rate := 0.15

@onready var shell_eject = $ShellEject
@onready var camera = $"../Camera2D"
@onready var player = get_tree().get_first_node_in_group("player")
@onready var sprite = $Sprite2D
@onready var muzzle = $Muzzle
@onready var shoot_sound: AudioStreamPlayer2D = $ShootSound

var recoil_rotation := 0.0
var recoil_offset := Vector2.ZERO
var sprite_default_pos := Vector2.ZERO
var can_shoot := true


func _ready():
	z_index = 1

	var off: Vector2 = sprite.position + sprite.offset
	sprite.position = Vector2.ZERO
	sprite.offset = Vector2.ZERO
	muzzle.position -= off
	shell_eject.position -= off
	sprite_default_pos = sprite.position


func _process(delta):
	if player == null:
		return

	var center: Vector2 = player.get_node("AnimatedSprite2D").global_position + HOLD_OFFSET
	var mouse := get_global_mouse_position()

	global_position = center
	look_at(mouse)
	global_position += transform.x * HOLD_DISTANCE
	sprite.flip_v = mouse.x < center.x

	if Input.is_action_pressed("shoot") and can_shoot:
		shoot()

	recoil_offset = recoil_offset.lerp(Vector2.ZERO, 18.0 * delta)
	sprite.position = sprite_default_pos + recoil_offset
	recoil_rotation = lerp(recoil_rotation, 0.0, 20.0 * delta)
	sprite.rotation = recoil_rotation


func shoot():
	can_shoot = false

	recoil_rotation = randf_range(-0.08, 0.08)
	recoil_offset = Vector2(randf_range(-4.5, -3.5), randf_range(-0.8, 0.8))

	var shell = SHELL.instantiate()
	shell.global_position = shell_eject.global_position
	shell.rotation = rotation
	get_tree().current_scene.add_child(shell)

	camera.shake(4.0)

	var bullet = bullet_scene.instantiate()
	bullet.global_position = muzzle.global_position
	bullet.direction = (get_global_mouse_position() - muzzle.global_position).normalized()
	get_tree().current_scene.add_child(bullet)

	shoot_sound.play()

	await get_tree().create_timer(fire_rate).timeout
	can_shoot = true
