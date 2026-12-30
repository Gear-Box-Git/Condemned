extends SceneTree
## Writes the engine's licence and its third-party notices to the file named after "--".


func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("GODOT ENGINE\n\n%s\n\nTHIRD-PARTY PARTS OF THE ENGINE\n" % Engine.get_license_text())
	for part in Engine.get_copyright_info():
		f.store_string("\n%s\n" % part.name)
		for piece: Dictionary in part.parts:
			f.store_string("  (c) %s\n  Licence: %s\n" % ["\n  (c) ".join(piece.copyright), piece.license])
	var texts := Engine.get_license_info()
	for id: String in texts:
		f.store_string("\n\n%s\n\n%s\n" % [id, texts[id]])
	f.close()
	quit()
