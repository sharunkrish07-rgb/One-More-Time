extends Node2D

@export var bowling_ball_scene: PackedScene

@export_group("Spawning")
@export var spawn_interval: float = 4
@export var min_spawn_distance: float = 250.0
@export var max_spawn_distance: float = 450.0

var spawning := false
var speed_multiplier := 1.0
var loop_running := false
var rng := RandomNumberGenerator.new()
var player: Node2D
var balls: Array[Node] = []


func _ready() -> void:
	rng.randomize()


func _process(_delta: float) -> void:
	if is_instance_valid(player) and player.dead:
		stop_wave()
		_clear_spawned()


func start_wave(multiplier: float = 1.0) -> void:
	speed_multiplier = multiplier
	spawning = true
	start_spawning()


func stop_wave() -> void:
	spawning = false


func start_spawning() -> void:
	if loop_running:
		return
	loop_running = true

	while is_inside_tree() and spawning:
		spawn_enemy()
		await get_tree().create_timer(spawn_interval / speed_multiplier).timeout

	loop_running = false


func spawn_enemy() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	if bowling_ball_scene == null or not is_instance_valid(player) or player.dead:
		return

	var angle := rng.randf_range(-PI, PI)
	var distance := rng.randf_range(min_spawn_distance, max_spawn_distance)

	var ball = bowling_ball_scene.instantiate()
	get_tree().current_scene.add_child(ball)
	ball.global_position = player.global_position + Vector2.RIGHT.rotated(angle) * distance
	balls.append(ball)


func _clear_spawned() -> void:
	for ball in balls:
		if is_instance_valid(ball):
			ball.queue_free()
	balls.clear()
