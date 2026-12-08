extends CanvasLayer

@onready var panel: PanelContainer = $PanelContainer
@onready var dismiss_button: Button = $PanelContainer/MarginContainer/VBoxContainer/DismissButton

var _is_animating: bool = false

func _ready() -> void:
	dismiss_button.pressed.connect(_close_popup)
	open_popup()

func _unhandled_input(event: InputEvent) -> void:
	if _is_animating:
		return

	# Press H (toggle_help) anytime to open or close the controls bubble
	if event.is_action_pressed("Help"):
		if panel.visible:
			_close_popup()
		else:
			open_popup()
		get_viewport().set_input_as_handled()
		return

	# While open click button to close window
	if panel.visible and (event.is_action_pressed("ui_accept")):
		_close_popup()

func open_popup() -> void:
	if _is_animating:
		return
	_is_animating = true
	panel.modulate.a = 0.0
	panel.visible = true
	dismiss_button.grab_focus()

	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.2)
	await tween.finished
	_is_animating = false

func _close_popup() -> void:
	if _is_animating or not panel.visible:
		return
	_is_animating = true

	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 0.0, 0.2)
	await tween.finished
	panel.visible = false
	_is_animating = false
