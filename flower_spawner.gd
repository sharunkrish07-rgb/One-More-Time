extends Node2D

@export var flower_scene: PackedScene

@export_group("Spawning")
@export var spawn_interval: float = 4.0
@export var min_spawn_distance: float = 220.0
@export var max_spawn_distance: float = 450.0
@export var screen_margin: float = 50.0

var spawning := false
var speed_multiplier := 1.0
var loop_running := false
var rng := RandomNumberGenerator.new()
var player: Node2D
var flowers: Array[Node] = []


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

	if flower_scene == null or not is_instance_valid(player) or player.dead:
		return

	var screen_size := get_viewport().get_visible_rect().size
	var canvas_inverse := get_viewport().get_canvas_transform().affine_inverse()

	for i in range(60):
		var screen_position := Vector2(
			rng.randf_range(screen_margin, screen_size.x - screen_margin),
			rng.randf_range(screen_margin, screen_size.y - screen_margin)
		)
		var world_position: Vector2 = canvas_inverse * screen_position
		var distance := world_position.distance_to(player.global_position)

		if distance >= min_spawn_distance and distance <= max_spawn_distance:
			var flower = flower_scene.instantiate()
			get_tree().current_scene.add_child(flower)
			flower.global_position = world_position
			flowers.append(flower)
			return


func _clear_spawned() -> void:
	for flower in flowers:
		if is_instance_valid(flower):
			flower.queue_free()
	flowers.clear()
