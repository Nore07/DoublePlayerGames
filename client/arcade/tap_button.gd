extends Button


# Some touch drivers coalesce the entire drag into a release at a new
# position. Cancel before BaseButton dispatches its cached inside press.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_pressed() and not disabled and not get_global_rect().has_point(event.position):
			disabled = true
			disabled = false
