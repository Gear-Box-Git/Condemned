class_name TitleScreen
extends MenuScreen
## The first thing anyone sees. Any device may start.


func _init() -> void:
	super()
	view = &"title"
	accept_hint = "Start"
	back_hint = ""


func build() -> void:
	var box := UiStyle.column(4)
	box.position = Vector2(110, 96)
	add_child(box)
	var word := UiStyle.panel(UiStyle.RED, 38, 6)
	word.add_child(UiStyle.label(Flow.GAME_NAME.to_upper(), 128, UiStyle.PAPER, UiStyle.heavy()))
	word.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(word)
	var line := UiStyle.panel(UiStyle.SLAB, 38, 14)
	line.add_child(UiStyle.label("Get knocked out. Bring something down.", 38, UiStyle.PAPER, UiStyle.font(110, 700)))
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(line)


func nav(action: StringName, _device: int) -> bool:
	if action == &"accept":
		UiStyle.sound(&"ui_accept")
		host.push(ModeScreen.new())
	# Nothing to go back to: quitting is a choice on the next page.
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		nav(&"accept", HumanDriver.DEVICE_KEYBOARD)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
