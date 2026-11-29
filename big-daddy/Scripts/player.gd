extends CharacterBody2D

@export var speed: float = 150.0

@onready var anim_player: AnimationPlayer = $AnimationPlayer

# Tracks the last direction faced so idle plays the right direction
var last_direction: String = "down"

func _physics_process(_delta: float) -> void:
	# 1. Get input vector (works with WASD or Arrow keys by default)
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	# 2. Move the character
	velocity = input_dir * speed
	move_and_slide()
	
	# 3. Update the animation
	update_animation(input_dir)

func update_animation(input_dir: Vector2) -> void:
	if input_dir == Vector2.ZERO:
		# Player stopped moving -> play idle in the last faced direction
		anim_player.play("idle_" + last_direction)
	else:
		# Determine primary facing direction (prioritizes horizontal or vertical)
		if abs(input_dir.x) > abs(input_dir.y):
			last_direction = "right" if input_dir.x > 0 else "left"
		else:
			last_direction = "down" if input_dir.y > 0 else "up"
			
		anim_player.play("walk_" + last_direction)
