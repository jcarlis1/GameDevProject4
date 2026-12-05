extends CharacterBody2D

@export var speed: float = 150.0
@export_range(0.1, 1.0, 0.05) var carry_speed_multiplier: float = 0.60 # 65% speed while carrying

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var carry_point: Marker2D = $CarryPoint

# Tracks the last direction faced so idle plays the right direction
var last_direction: String = "down"
var held_log: WoodenLog = null
var facing_vector: Vector2 = Vector2.DOWN


func _physics_process(_delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	# Apply weight penalty while holding the log
	var active_speed: float = speed * (carry_speed_multiplier if held_log != null else 1.0)
	
	velocity = input_dir * active_speed
	move_and_slide()
	
	update_animation(input_dir)

func update_animation(input_dir: Vector2) -> void:
	if input_dir == Vector2.ZERO:
		# Player stopped moving -> play idle in the last faced direction
		anim_player.play("idle_" + last_direction)
	else:
		# Determine primary facing direction (prioritizes horizontal or vertical)
		if abs(input_dir.x) > abs(input_dir.y):
			last_direction = "right" if input_dir.x > 0 else "left"
			facing_vector = Vector2.RIGHT if input_dir.x > 0 else Vector2.LEFT
		else:
			last_direction = "down" if input_dir.y > 0 else "up"
			facing_vector = Vector2.DOWN if input_dir.y > 0 else Vector2.UP
			
		anim_player.play("walk_" + last_direction)

func _unhandled_input(event: InputEvent) -> void:
	if held_log == null:
		return
		
	# Prevent throwing or double-swinging mid-attack
	if held_log.current_state == WoodenLog.State.SWINGING:
		return
		
	if event.is_action_pressed("attack"):
		held_log.swing(facing_vector, self)
	elif event.is_action_pressed("throw"):
		throw_held_log()

func pick_up_log(log_node: WoodenLog) -> void:
	if held_log != null:
		return # Already carrying one
		
	held_log = log_node
	held_log.set_state(WoodenLog.State.HELD)
	
	# Reparent onto CarryPoint and snap to (0, 0) local coordinates
	held_log.call_deferred("reparent", carry_point, false)
	held_log.set_deferred("position", Vector2.ZERO)

func throw_held_log() -> void:
	var log_to_throw: WoodenLog = held_log
	held_log = null
	
	# Pass get_parent() (your Level node) so the log detaches from the Player
	log_to_throw.throw(facing_vector, get_parent(), self)
