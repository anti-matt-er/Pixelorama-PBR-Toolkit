@tool
extends SubViewport


@onready var path: String = get_script().get_path().get_base_dir() + "/icon.png"

@export_tool_button("Render") var _render := render


func render() -> void:
	get_texture().get_image().save_png(path)
