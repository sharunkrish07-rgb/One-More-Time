
extends Node2D

@export var coin_scene: PackedScene

@export_group("Spawning")
@export var spawn_count: int = 2
@export var spawn_interval: float = 3.0
@export var spawn_delay: float = 0.25
@export var min_spawn_distance: float = 250.0
@export var screen_margin: float = 50.0

var spawning := false
var speed_multiplier := 1.0
var current_wave := 1
var loop_running := false

var rng := RandomNumberGenerator.new()
var player: Node2D
var coins: Array[Node] = []


func _ready() -> void:
	rng.randomize()


	if coin_scene == null:
		push_error("CASINO ERROR: Coin Scene is not assigned!")


func _process(_delta: float) -> void:
	if is_instance_valid(player) and player.dead:
		stop_wave()
		_clear_spawned()


func start_wave(multiplier: float = 1.0, wave_number: int = 1) -> void:

	speed_multiplier = maxf(multiplier, 0.01)
	current_wave = wave_number
	spawning = true

	start_spawning()


func stop_wave() -> void:
	spawning = false


func start_spawning() -> void:
	if loop_running:
		return

	loop_running = true

	while is_inside_tree() and spawning:

		var count := spawn_count
		var interval := spawn_interval

		if current_wave == 3:
			count = 6
			interval = 1.0
		elif current_wave == 4:
			count = 3
			interval = 1.0
		elif current_wave == 5:
			count = 5

		for i in range(count):
			if not spawning:
				break

			spawn_enemy()

			if i < count - 1:
				await get_tree().create_timer(spawn_delay).timeout

		if spawning:
			var actual_interval := interval

			if current_wave != 3 and current_wave != 4:
				actual_interval /= speed_multiplier

			await get_tree().create_timer(actual_interval).timeout

	loop_running = false


func spawn_enemy() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	if not is_instance_valid(player) or player.dead:
		return

	if coin_scene == null:
		push_error("CASINO ERROR: Coin Scene is not assigned!")
		return

	var coin = coin_scene.instantiate()
	get_tree().current_scene.add_child(coin)

	coin.global_position = _screen_position()
	coins.append(coin)



func _screen_position() -> Vector2:
	var screen_size := get_viewport().get_visible_rect().size
	var inverse := get_viewport().get_canvas_transform().affine_inverse()

	var best := player.global_position
	var best_distance := -1.0

	for i in range(30):
		var point: Vector2 = inverse * Vector2(
			rng.randf_range(screen_margin, screen_size.x - screen_margin),
			rng.randf_range(screen_margin, screen_size.y - screen_margin)
		)

		var distance := point.distance_to(player.global_position)

		if distance >= min_spawn_distance:
			return point

		if distance > best_distance:
			best_distance = distance
			best = point

	return best


func _clear_spawned() -> void:
	for coin in coins:
		if is_instance_valid(coin):
			coin.queue_free()

	coins.clear()
