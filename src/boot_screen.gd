extends CanvasLayer

const MATCH_SCENE := "res://src/main.tscn"
var spin := AtlasTexture.new()
var spin_start: int
var caption: Label
var progress: ProgressBar
var marker_path := OS.get_environment("SPIKE_STARTUP_READY")

func _ready() -> void:
	layer = 100
	add_to_group("startup_progress")
	DisplayServer.window_set_title("Spike Forever")
	if not marker_path.is_empty() and DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_MINIMIZED
	var background := ColorRect.new()
	background.color = Color("#07121e")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	background.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 280
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)

	var ball := TextureRect.new()
	if DisplayServer.get_name() != "headless" and OS.get_environment("SPIKE_STARTUP_READY").is_empty():
		spin.atlas = ImageTexture.create_from_image(Image.load_from_file("res://assets/ui/volleyball-spin.png"))
		spin.region = Rect2(2, 2, 192, 192)
		ball.texture = spin
		spin_start = Time.get_ticks_usec()
	ball.custom_minimum_size = Vector2(188, 188)
	ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(ball)

	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(caption)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 8
	progress.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#24364b")
	track.set_corner_radius_all(4)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#ffcd40")
	progress.add_theme_stylebox_override("background", track)
	progress.add_theme_stylebox_override("fill", fill)
	content.add_child(progress)
	update_progress(0, "Opening game" if english() else "Apertura del gioco")
	load_game.call_deferred()

func english() -> bool:
	var settings := ConfigFile.new()
	return settings.load("user://settings.cfg") == OK and settings.get_value("settings", "language", "it") == "en"

func _process(_delta: float) -> void:
	if spin.atlas == null:
		return
	var frame := int((Time.get_ticks_usec() - spin_start) * 60.0 / 1000000.0) % 180
	spin.region = Rect2((frame % 12) * 196 + 2, floori(frame / 12.0) * 196 + 2, 192, 192)

func update_progress(value: float, message: String) -> void:
	caption.text = message
	progress.value = value
	if not marker_path.is_empty():
		var marker := FileAccess.open(marker_path + ".progress", FileAccess.WRITE)
		if marker != null:
			marker.store_8(int(progress.value))
			marker.close()

func load_game() -> void:
	var status := ResourceLoader.load_threaded_request(MATCH_SCENE)
	if status != OK:
		load_failed()
		return
	while true:
		var state := ResourceLoader.load_threaded_get_status(MATCH_SCENE)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			load_failed()
			return
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(MATCH_SCENE) as PackedScene
	if scene == null:
		load_failed()
		return
	var game := scene.instantiate()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(game)
	get_tree().current_scene = game

func load_failed() -> void:
	caption.text = "Unable to load Spike Forever" if english() else "Impossibile caricare Spike Forever"
