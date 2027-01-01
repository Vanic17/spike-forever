extends CanvasLayer

const MATCH_SCENE := "res://src/main.tscn"
var progress: ProgressBar
var caption: Label

func _ready() -> void:
	layer = 100
	add_to_group("startup_progress")
	get_window().title = "Spike Forever"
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
	ball.texture = ImageTexture.create_from_image(Image.load_from_file("res://assets/ui/volleyball-icon.png"))
	ball.custom_minimum_size = Vector2(188, 188)
	ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(ball)

	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(caption)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 7
	progress.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#24364b")
	track.set_corner_radius_all(3)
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

func update_progress(value: float, message: String) -> void:
	progress.value = value
	caption.text = message

func load_game() -> void:
	var status := ResourceLoader.load_threaded_request(MATCH_SCENE)
	if status != OK:
		load_failed()
		return
	var fraction := []
	while true:
		var state := ResourceLoader.load_threaded_get_status(MATCH_SCENE, fraction)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			load_failed()
			return
		progress.value = float(fraction[0]) * 20 if not fraction.is_empty() else 0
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
