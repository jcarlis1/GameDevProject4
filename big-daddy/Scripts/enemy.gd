class_name EnemyBase
extends CharacterBody2D

@export var move_speed: float = 45.0
@export var wander_interval: float = 1.6
@export var squish_color: Color = Color(0.45, 0.85, 0.35, 1.0) # Tint for squish droplets
@export var max_wander_radius: float = 96.0 # 3 tiles (32px each); set to 0 for unlimited

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var squish_particles: GPUParticles2D = $SquishParticles

var _move_dir: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
var _is_squished: bool = false
var _spawn_position: Vector2

func _ready() -> void:
	_spawn_position = global_position
	add_to_group("enemies")
	squish_particles.modulate = squish_color
	_pick_new_wander_direction()

func _physics_process(delta: float) -> void:
	if _is_squished:
		return

	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_pick_new_wander_direction()

	velocity = _move_dir * move_speed
	move_and_slide()

	# Bounce off walls/fences/houses smoothly instead of getting stuck
	if get_slide_collision_count() > 0:
		_pick_new_wander_direction()

	_update_walk_animation()

func _pick_new_wander_direction() -> void:
	_wander_timer = randf_range(wander_interval * 0.6, wander_interval * 1.4)

	# If the enemy drifted beyond max_wander_radius, steer back toward its spawn point
	if max_wander_radius > 0.0 and global_position.distance_to(_spawn_position) > max_wander_radius:
		var to_home := _spawn_position - global_position
		if abs(to_home.x) > abs(to_home.y):
			_move_dir = Vector2.RIGHT if to_home.x > 0 else Vector2.LEFT
		else:
			_move_dir = Vector2.DOWN if to_home.y > 0 else Vector2.UP
		return

	var dirs: Array[Vector2] = [
		Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.ZERO
	]
	_move_dir = dirs.pick_random()

func _update_walk_animation() -> void:
	if _move_dir == Vector2.ZERO:
		anim_sprite.stop()
		return

	if abs(_move_dir.x) > abs(_move_dir.y):
		anim_sprite.play("walk_right" if _move_dir.x > 0 else "walk_left")
	else:
		anim_sprite.play("walk_down" if _move_dir.y > 0 else "walk_up")

# Call this from your WoodenLog hit detection (same way you break fences)
func squish() -> void:
	if _is_squished:
		return
	_is_squished = true
	velocity = Vector2.ZERO
	collision_shape.set_deferred("disabled", true)
	anim_sprite.stop()

	# Fire sideways squish burst
	squish_particles.restart()
	squish_particles.emitting = true

	# Flatten sprite like a pancake toward its base, then fade out
	var base_y := anim_sprite.position.y
	var tween := create_tween().set_parallel(true)
	tween.tween_property(anim_sprite, "scale", Vector2(1.75, 0.16), 0.12)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(anim_sprite, "position:y", base_y + 10.0, 0.12)
	tween.chain().tween_property(anim_sprite, "modulate:a", 0.0, 0.35).set_delay(0.25)
	tween.chain().tween_callback(queue_free)
