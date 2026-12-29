extends Node
## Pictures of the menus. Usage: tools/menu_capture.sh DIR name=press,press,... ...
## Each name starts from the title and plays its presses on keyboard 1; "p2:accept" uses the
## other keyboard. Without names it makes the usual set.
##
## Drawing is off between pictures: this needs a fixed frame rate and no GPU particles.

const USUAL := {
	"title": "", "modes": "accept", "players": "accept,top,accept,p2:accept,p2:right,accept",
	"maps": "accept,top,accept,accept,accept", "job": "accept,top,down,down,accept,accept",
	"practice": "accept,top,down,down,down,accept,accept,accept,up",
	"settings": "accept,top,down,down,down,down,down,accept,down,down,down",
	"controls": "accept,top,down,down,down,down,down,accept,up,accept,down", "credits": "accept,top,up,up,accept"
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var jobs := {}
	for a in args.slice(1):
		var kv := a.split("=")
		jobs[kv[0]] = kv[1] if kv.size() > 1 else USUAL[kv[0]]
	if jobs.is_empty():
		jobs = USUAL
	var menus := Menus.new()
	add_child(menus)
	for title: String in jobs:
		RenderingServer.render_loop_enabled = false
		menus.host.clear()
		menus.seats.device.fill(GameConfig.DEVICE_BOT)
		menus.host.push(TitleScreen.new())
		await get_tree().process_frame
		for press: String in String(jobs[title]).split(",", false):
			if press == "top":
				menus.host.top().list.select(0)
			elif press.begins_with("p2:"):
				menus.host.input.pressed.emit(StringName(press.substr(3)), HumanDriver.DEVICE_KEYBOARD_2)
			else:
				menus.host.input.pressed.emit(StringName(press), HumanDriver.DEVICE_KEYBOARD)
			await get_tree().process_frame
		menus.stage.look_from(menus.host.top().view, true)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [args[0], title]
		get_viewport().get_texture().get_image().save_png(file)
		print("saved ", file)
	get_tree().quit()
