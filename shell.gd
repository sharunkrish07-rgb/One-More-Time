extends RigidBody2D

func _ready():
	gravity_scale = 0.0

	linear_velocity = Vector2(
		randf_range(-120.0, -80.0),
		randf_range(-80.0, 80.0)
	).rotated(rotation)

	angular_velocity = randf_range(-15.0, 15.0)

	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.0)
	tween.tween_callback(queue_free)
