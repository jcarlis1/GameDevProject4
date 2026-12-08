class_name BreakableTree
extends StaticBody2D

@export var max_hits: int = 3
@export var particle_tint: Color = Color(0.45, 0.3, 0.18, 1.0) # Bark / wood chip tint
@export var break_camera_shake: float = 6.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var smash_particles: GPUParticles2D = $SmashParticles
@onready var smash_sound: AudioStreamPlayer2D = $SmashSound

var _hits_taken: int = 0
var _is_destroyed: bool = false

func _ready() -> void:
	add_to_group("breakable_trees")
	smash_particles.modulate = particle_tint

func take_hit() -> void:
	if _is_destroyed:
		return

	_hits_taken += 1
	_play_hit_sound()

	if _hits_taken < max_hits:
		_play_hit_shake()
	else:
		_destroy_tree()

func _play_hit_sound() -> void:
	if smash_sound.stream:
		# Slightly higher pitch on chops, heavier pitch on the final break
		if _hits_taken < max_hits:
			smash_sound.pitch_scale = randf_range(1.05, 1.2)
		else:
			smash_sound.pitch_scale = randf_range(0.85, 0.95)
		smash_sound.play()

func _play_hit_shake() -> void:
	var base_x := sprite.position.x
	var tween := create_tween()
	sprite.modulate = Color(1.35, 1.35, 1.35, 1.0)
	tween.tween_property(sprite, "position:x", base_x + 4.0, 0.04)
	tween.tween_property(sprite, "position:x", base_x - 4.0, 0.04)
	tween.tween_property(sprite, "position:x", base_x, 0.04)
	tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.12)

func _destroy_tree() -> void:
	_is_destroyed = true
	sprite.visible = false
	collision_shape.set_deferred("disabled", true)

	smash_particles.restart()
	smash_particles.emitting = true
	_trigger_camera_shake(break_camera_shake, 28.0)

	await get_tree().create_timer(0.8).timeout
	queue_free()

func _trigger_camera_shake(strength: float, decay: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(strength, decay)
