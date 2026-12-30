class_name Display
extends RefCounted
## Applies the picture settings: full screen and quality.

const QUALITIES: Array[String] = ["low", "medium", "high"]


static func apply(viewport: Viewport) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Capture runs choose their own window.
	if OS.get_cmdline_user_args().is_empty():
		var want := DisplayServer.WINDOW_MODE_WINDOWED
		if Saves.setting("fullscreen"):
			want = DisplayServer.WINDOW_MODE_FULLSCREEN
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	var level := maxi(QUALITIES.find(String(Saves.setting("quality"))), 0)
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][level]
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = [0.7, 1.0, 1.0][level]
	viewport.mesh_lod_threshold = [3.0, 1.5, 1.0][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096][level], true)
	var soft: Array = [
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft[level])
	RenderingServer.environment_set_ssao_quality(
		[RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW,
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM][level], true, 0.5, 2, 50.0, 300.0
	)
