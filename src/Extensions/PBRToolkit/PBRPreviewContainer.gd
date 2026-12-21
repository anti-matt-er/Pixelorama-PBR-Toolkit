class_name PBRPreviewContainer
extends PanelContainer


const ROTATION_SPEED := 0.005
const ZOOM_INCREMENT := 0.1
const MIN_ZOOM_Z := 0.502 # +0.002 to account for camera near-clip of 0.001
const MAX_ZOOM_Z := 10.0
const MAX_CUBE_PITCH := PI * 0.5
const MAX_PLANE_PITCH := PI * 0.49 # Stop short of 90° so the plane doesn't go invisible
const DEFAULT_BUMP_ENABLED := true
const DEFAULT_BUMP_STRENGTH := 8.0
const BUTTON_ON_MODULATE := 1.0
const BUTTON_OFF_MODULATE := 0.5
const BUTTON_DISABLED_MODULATE := 0.25
const TRANSPARENT_CHECKER_SCENE := preload("res://src/UI/Nodes/TransparentChecker.tscn")
const RELOAD_ICON := preload("res://assets/graphics/misc/icon_reload.png")
const NEW_LAYER_ICON := preload("res://assets/graphics/layers/new.png")
const NEW_GROUP_ICON := preload("res://assets/graphics/layers/group_new.png")
const PREVIEW_PLANE_ICON := preload("res://assets/graphics/tools/rectangletool.png")
const PREVIEW_CUBE_ICON := preload("res://assets/graphics/tools/isometricboxtool.png")
const DEFAULT_SHADER := preload("res://src/Extensions/PBRToolkit/PBRShader.gdshader")

class PBRData:
	var layer_name: String
	var option_button: OptionButton
	var layer_button: TextureButton
	var group_button: TextureButton
	var texture: ImageTexture
	var default_image: Image
	var alpha_enabled: bool
	var process_image: Callable
	
	@warning_ignore("shadowed_variable")
	func _init(
		container: PBRPreviewContainer,
		layer_name: String,
		option_button: OptionButton,
		layer_button: TextureButton,
		group_button: TextureButton,
		texture: ImageTexture,
		default_image: Image,
		alpha_enabled: bool = false,
		process_image: Callable = Callable()
	) -> void:
		self.layer_name = layer_name
		self.option_button = option_button
		self.layer_button = layer_button
		self.group_button = group_button
		self.texture = texture
		self.alpha_enabled = alpha_enabled
		self.default_image = default_image
		if process_image.is_null():
			self.process_image = func(image: Image):
				return image
		else:
			self.process_image = process_image
			
		
		option_button.item_selected.connect(container._update_texture.bind(self))
		layer_button.pressed.connect(container.create_and_assign_layer.bind(self, false))
		group_button.pressed.connect(container.create_and_assign_layer.bind(self, true))

@onready var preview_container: Control = %PreviewContainer
@onready var preview_viewport: SubViewportContainer = %PreviewViewportContainer
@onready var preview_zoom_slider: VSlider = %PreviewZoomSlider
@onready var preview_reset_button: TextureButton = %PreviewResetButton
@onready var preview_plane_button: TextureButton = %PreviewPlaneButton
@onready var preview_cube_button: TextureButton = %PreviewCubeButton
@onready var bump_checkbox: CheckBox = %BumpCheckbox
@onready var bump_slider: ValueSlider = %BumpSlider
@onready var shader_option: OptionButton = %ShaderOptionButton
@onready var pbr_preview_mesh: PBRPreviewMesh = %PBRPreviewMesh
@onready var camera: Camera3D = %Camera
@onready var initial_camera_pos := camera.position
@onready var albedo := PBRData.new(
	self,
	"Albedo",
	%AlbedoOptionButton,
	%AlbedoLayerButton,
	%AlbedoGroupButton,
	pbr_preview_mesh.albedo,
	pbr_preview_mesh.default_albedo,
	true
)
@onready var metallic := PBRData.new(
	self,
	"Metallic",
	%MetallicOptionButton,
	%MetallicLayerButton,
	%MetallicGroupButton,
	pbr_preview_mesh.metallic,
	pbr_preview_mesh.default_metallic
)
@onready var roughness := PBRData.new(
	self,
	"Roughness",
	%RoughnessOptionButton,
	%RoughnessLayerButton,
	%RoughnessGroupButton,
	pbr_preview_mesh.roughness,
	pbr_preview_mesh.default_roughness
)
@onready var emission := PBRData.new(
	self,
	"Emission",
	%EmissionOptionButton,
	%EmissionLayerButton,
	%EmissionGroupButton,
	pbr_preview_mesh.emission,
	pbr_preview_mesh.default_emission
)
@onready var ambient_occlusion := PBRData.new(
	self,
	"AO",
	%AmbientOcclusionOptionButton,
	%AmbientOcclusionLayerButton,
	%AmbientOcclusionGroupButton,
	pbr_preview_mesh.ambient_occlusion,
	pbr_preview_mesh.default_ambient_occlusion
)
@onready var normal := PBRData.new(
	self,
	"Normal",
	%NormalOptionButton,
	%NormalLayerButton,
	%NormalGroupButton,
	pbr_preview_mesh.normal,
	pbr_preview_mesh.default_bump,
	false,
	func(image: Image):
		if bump_enabled[Global.current_project.get_instance_id()]:
			image.bump_map_to_normal_map(bump_strength[Global.current_project.get_instance_id()])
)
@onready var custom := PBRData.new(
	self,
	"Custom",
	%CustomOptionButton,
	%CustomLayerButton,
	%CustomGroupButton,
	pbr_preview_mesh.custom,
	pbr_preview_mesh.default_custom
)

var layers: Dictionary[int, Array] = {}
var selected_layers: Dictionary[int, Dictionary] = {}
var serialized_layers: Dictionary[int, Dictionary] = {}
var pbr_lookup: Dictionary[String, PBRData] = {}
var last_mouse_position := Vector2.ZERO
var rotating_preview := false
var accumulated_preview_rotation := Vector2.ZERO
var dragging_preview := false
var accumulated_preview_drag := Vector2.ZERO
var bump_enabled: Dictionary[int, bool]
var bump_strength: Dictionary[int, float]
var last_frame := 0
var updating_textures := false
var last_layer_selected

signal layer_selected(layer_type)


func _ready() -> void:
	_setup_ui()
	
	for layer: PBRData in [
		albedo, metallic, roughness, emission, ambient_occlusion, normal, custom
	]:
		pbr_lookup[layer.layer_name] = layer
	
	Global.project_created.connect(_attach_deserializer)
	Global.project_switched.connect(_on_project_switched)
	Global.project_data_changed.connect(_on_project_data_changed)
	Global.cel_switched.connect(_on_cel_switched)
	Global.canvas.draw.connect(_update_all_textures)
	
	preview_viewport.gui_input.connect(_preview_viewport_gui_input)
	preview_zoom_slider.value_changed.connect(zoom_camera_from_slider)
	preview_reset_button.pressed.connect(reset_camera)
	pbr_preview_mesh.mesh_changed.connect(_on_preview_mesh_changed)
	preview_plane_button.pressed.connect(_change_preview_mesh.bind(PBRPreviewMesh.MeshType.PLANE))
	preview_cube_button.pressed.connect(_change_preview_mesh.bind(PBRPreviewMesh.MeshType.CUBE))
	update_zoom_slider()


func startup() -> void:
	if Global.current_project:
		_attach_deserializer(Global.current_project)
	
	if Global.current_project and not Global.current_project.is_empty():
		# This should happen when enabling the extension with an already loaded project
		deserialize_layers({
			"metadata": {
				"PBRSettings": Global.current_project.get_meta(&"PBRSettings", {}),
				"PBRLayers": Global.current_project.get_meta(&"PBRLayers", {})
			}
		}, Global.current_project)
	else:
		_update_layers()
		_update_all_textures()
	
	_update_preview_mesh_buttons()


func _setup_ui() -> void:
	bump_checkbox.toggled.connect(toggle_bump)
	bump_slider.value_changed.connect(set_bump_strength)
	
	shader_option.pressed.connect(update_shader_options)
	shader_option.item_selected.connect(set_shader)
	# allow reselect so we can force re-loading the shader after making changes to the shader file
	shader_option.allow_reselect = true 
	# show the default shader as selected in the option button
	update_shader_options()
	shader_option.select(0)
	
	var transparent_checker: ColorRect = TRANSPARENT_CHECKER_SCENE.instantiate()
	transparent_checker.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_container.add_child(transparent_checker)
	preview_container.move_child(transparent_checker, 0)
	
	preview_reset_button.texture_normal = RELOAD_ICON
	preview_plane_button.texture_normal = PREVIEW_PLANE_ICON
	preview_cube_button.texture_normal = PREVIEW_CUBE_ICON
	
	albedo.layer_button.texture_normal = NEW_LAYER_ICON
	metallic.layer_button.texture_normal = NEW_LAYER_ICON
	roughness.layer_button.texture_normal = NEW_LAYER_ICON
	emission.layer_button.texture_normal = NEW_LAYER_ICON
	ambient_occlusion.layer_button.texture_normal = NEW_LAYER_ICON
	normal.layer_button.texture_normal = NEW_LAYER_ICON
	custom.layer_button.texture_normal = NEW_LAYER_ICON
	
	albedo.group_button.texture_normal = NEW_GROUP_ICON
	metallic.group_button.texture_normal = NEW_GROUP_ICON
	roughness.group_button.texture_normal = NEW_GROUP_ICON
	emission.group_button.texture_normal = NEW_GROUP_ICON
	ambient_occlusion.group_button.texture_normal = NEW_GROUP_ICON
	normal.group_button.texture_normal = NEW_GROUP_ICON
	custom.group_button.texture_normal = NEW_GROUP_ICON


func _on_project_data_changed(_project: Project) -> void:
	_update_all_textures()
	pbr_preview_mesh.resize(Global.current_project.size)
	_update_preview_mesh_buttons()


func _attach_deserializer(project: Project) -> void:
	project.about_to_deserialize.connect(deserialize_layers.bind(project).call_deferred)


func deserialize_layers(dict: Dictionary, project: Project) -> void:
	var project_id := project.get_instance_id()
	var metadata: Dictionary = dict.get("metadata", {})
	
	var settings: Dictionary = metadata.get("PBRSettings", {})
	bump_enabled[project_id] = settings.get("bump_enabled", bump_enabled.get(project_id, DEFAULT_BUMP_ENABLED))
	bump_checkbox.set_pressed_no_signal(bump_enabled[project_id])
	bump_strength[project_id] = settings.get("bump_strength", bump_strength.get(project_id, DEFAULT_BUMP_STRENGTH))
	bump_slider.set_value_no_signal_update_display(bump_strength[project_id])
	bump_slider.editable = bump_enabled[project_id]
	normal.default_image = pbr_preview_mesh.default_bump if bump_enabled[project_id] else pbr_preview_mesh.default_normal
	
	var project_layers: Dictionary = metadata.get("PBRLayers", {})
	serialized_layers[project_id] = project_layers
	
	if not selected_layers.has(project_id):
		selected_layers[project_id] = {}
	for layer_name in project_layers.keys():
		var layer_index = project_layers[layer_name]
		if layer_index != null:
			selected_layers[project_id][layer_name] = project.layers[int(layer_index)]
	
	_update_layers()
	_update_all_textures(true)


func select_layer_type(layer_type) -> void:
	if layer_type != last_layer_selected:
		layer_selected.emit(layer_type)
		last_layer_selected = layer_type


func get_layer_image(layer: BaseLayer, pbr_data: PBRData, frame_index: int = Global.current_project.current_frame) -> Image:
	var project := Global.current_project
	var frame := project.frames[frame_index]
	var image := project.new_empty_image()
	var cel := frame.cels[project.layers.find(layer)]
	var was_hidden := !layer.visible
	
	if was_hidden:
		layer.visible = true
	
	var layer_image: Image
	if layer is GroupLayer:
		layer_image = layer.display_effects(cel, layer.blend_children(frame))
	else:
		layer_image = layer.display_effects(cel)
	
	if pbr_data.alpha_enabled:
		image.copy_from(layer_image)
	else:
		image.fill(pbr_data.default_image.get_pixel(0, 0))
		image.blend_rect(layer_image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	
	if was_hidden:
		layer.visible = false
	
	pbr_data.process_image.call(image)
	
	return image


func get_layer_pbr_image(layer_data: Dictionary, frame_index: int) -> Image:
	if layer_data.has("layer"):
		return get_layer_image(layer_data.layer, layer_data.pbr, frame_index)
	else:
		var project := Global.current_project
		var image := ImageExtended.create_custom(
			project.size.x, project.size.y, false, project.get_image_format(), project.is_indexed()
		)
		var r = get_layer_image(layer_data.r.layer, layer_data.r.pbr, frame_index) if layer_data.has("r") else image
		var g = get_layer_image(layer_data.g.layer, layer_data.g.pbr, frame_index) if layer_data.has("g") else image
		var b = get_layer_image(layer_data.b.layer, layer_data.b.pbr, frame_index) if layer_data.has("b") else image
		
		for x in range(project.size.x):
			for y in range(project.size.y):
				image.set_pixel(x, y, Color(
					r.get_pixel(x, y).r,
					g.get_pixel(x, y).g,
					b.get_pixel(x, y).b
				))
		
		return image
	
	return


func create_layer(layer_name: String, default_image: Image, group: bool) -> BaseLayer:
	var project := Global.current_project
	
	var unique_name := layer_name
	var name_available := false
	var suffix := 1
	
	while not name_available:
		name_available = true
		for layer in project.layers:
			if layer.name == unique_name:
				name_available = false
				suffix += 1
				unique_name = "{name} {suffix}".format({
					"name": layer_name,
					"suffix": suffix
				})
				break
	
	var layer: BaseLayer
	if group:
		layer = GroupLayer.new(project, unique_name)
	else:
		layer = PixelLayer.new(project, unique_name)
	
	# We want our new layer to be at the topmost level, but no method exists to
	# support this. The following is taken from the add_layer method of
	# AnimationTimeline.gd but removes the reparenting logic to allow the new
	# layer to be topmost.

	var cels := []
	for f in project.frames:
		var cel = layer.new_empty_cel()
		if !group:
			cel.get_image().fill(default_image.get_pixel(0, 0))
		cels.append(cel)
	
	var new_layer_idx = project.layers.size()
	
	project.undo_redo.create_action("Add Layer")
	project.undo_redo.add_do_method(project.add_layers.bind([layer], [new_layer_idx], [cels]))
	project.undo_redo.add_undo_method(project.remove_layers.bind([new_layer_idx]))
	project.undo_redo.add_do_method(project.change_cel.bind(-1, new_layer_idx))
	project.undo_redo.add_undo_method(project.change_cel.bind(-1, project.current_layer))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()
	
	return layer


func create_and_assign_layer(pbr_data: PBRData, group: bool) -> void:
	var layer = create_layer(pbr_data.layer_name, pbr_data.default_image, group)
	var layer_index := layers[Global.current_project.get_instance_id()].find(layer)
	pbr_data.option_button.select(layer_index+1)
	pbr_data.option_button.item_selected.emit(layer_index+1)
	
	select_layer_type(pbr_data.layer_name)


func _update_layers() -> void:
	var project := Global.current_project
	var current_project_id := project.get_instance_id()
	
	if not bump_enabled.has(current_project_id):
		bump_enabled[current_project_id] = DEFAULT_BUMP_ENABLED
	if not bump_strength.has(current_project_id):
		bump_strength[current_project_id] = DEFAULT_BUMP_STRENGTH
	
	bump_checkbox.set_pressed_no_signal(bump_enabled[current_project_id])
	bump_slider.set_value_no_signal_update_display(bump_strength[current_project_id])
	bump_slider.editable = bump_enabled[current_project_id]
	
	if not project.layers_updated.is_connected(_update_layers):
		project.layers_updated.connect(_update_layers)
	
	var project_layers: Array[BaseLayer] = project.layers.duplicate()
	layers[current_project_id] = project_layers
	
	for layer in project_layers:
		if not layer.name_changed.is_connected(_update_layers):
			layer.name_changed.connect(_update_layers)
	
	for option_button: OptionButton in [
		albedo.option_button,
		metallic.option_button,
		roughness.option_button,
		emission.option_button,
		ambient_occlusion.option_button,
		normal.option_button,
		custom.option_button
	]:
		option_button.clear()
		option_button.add_item("")
		
		for i in range(project_layers.size()):
			option_button.add_item(project_layers[i].name, i+1)
	
	if not project_layers.is_empty() and selected_layers.has(current_project_id):
		var selected = selected_layers[current_project_id]
		if selected.has("Albedo") and selected.Albedo and project_layers.has(selected.Albedo):
			albedo.option_button.select(project_layers.find(selected.Albedo)+1)
		if selected.has("Metallic") and selected.Metallic and project_layers.has(selected.Metallic):
			metallic.option_button.select(project_layers.find(selected.Metallic)+1)
		if selected.has("Roughness") and selected.Roughness and project_layers.has(selected.Roughness):
			roughness.option_button.select(project_layers.find(selected.Roughness)+1)
		if selected.has("Emission") and selected.Emission and project_layers.has(selected.Emission):
			emission.option_button.select(project_layers.find(selected.Emission)+1)
		if selected.has("AO") and selected.AO and project_layers.has(selected.AO):
			ambient_occlusion.option_button.select(project_layers.find(selected.AO)+1)
		if selected.has("Normal") and selected.Normal and project_layers.has(selected.Normal):
			normal.option_button.select(project_layers.find(selected.Normal)+1)
		if selected.has("Custom") and selected.Custom and project_layers.has(selected.Custom):
			custom.option_button.select(project_layers.find(selected.Custom)+1)


func _update_texture(layer_number: int, pbr_data: PBRData) -> void:
	var current_project_id := Global.current_project.get_instance_id()
	var project_layers: Array[BaseLayer] = layers.get(current_project_id, [] as Array[BaseLayer])
	if not selected_layers.has(current_project_id):
		selected_layers[current_project_id] = {}
		serialized_layers[current_project_id] = {}
	if layer_number <= 0 || project_layers.size() < layer_number:
		selected_layers[current_project_id][pbr_data.layer_name] = null
		serialized_layers[current_project_id][pbr_data.layer_name] = null
		pbr_data.texture.set_image(pbr_data.default_image)
	else:
		var layer := project_layers[layer_number-1]
		selected_layers[current_project_id][pbr_data.layer_name] = layer
		serialized_layers[current_project_id][pbr_data.layer_name] = layer_number-1
		pbr_data.texture.set_image(get_layer_image(layer, pbr_data))
		
		if layer == Global.current_project.layers[Global.current_project.current_layer]:
			select_layer_type(pbr_data.layer_name)
	
	Global.current_project.set_meta(&"PBRLayers", serialized_layers[current_project_id])


func _update_all_textures(force := false) -> void:
	if not force and updating_textures:
		# This check ensures we don't update textures more than once per frame
		# NOTE: This may need revisiting if we ever need the state of the PBR
		# layers to change immediately after the call, but it works well for now
		return
	
	updating_textures = true
	
	_update_texture.call_deferred(albedo.option_button.selected, albedo)
	_update_texture.call_deferred(metallic.option_button.selected, metallic)
	_update_texture.call_deferred(roughness.option_button.selected, roughness)
	_update_texture.call_deferred(emission.option_button.selected, emission)
	_update_texture.call_deferred(ambient_occlusion.option_button.selected, ambient_occlusion)
	_update_texture.call_deferred(normal.option_button.selected, normal)
	_update_texture.call_deferred(custom.option_button.selected, custom)
	
	set_deferred(&"updating_textures", false)


func _on_project_switched() -> void:
	_update_layers()
	_update_all_textures()
	pbr_preview_mesh.resize(Global.current_project.size)
	_update_preview_mesh_buttons()
	reset_camera()


func _on_cel_switched() -> void:
	var project = Global.current_project
	var current_project_id := project.get_instance_id()
	var current_layer: BaseLayer = project.layers[project.current_layer]
	
	if not current_layer or not selected_layers.has(current_project_id):
		select_layer_type(null)
		return
	
	var selected := selected_layers[current_project_id]
	var selected_layer_type = selected.find_key(current_layer)
	
	if not selected_layer_type:
		for layer_type in selected.keys():
			var layer: BaseLayer = selected[layer_type]
			if not layer:
				continue
			
			if layer.is_ancestor_of(current_layer):
				selected_layer_type = layer_type
				break
	
	select_layer_type(selected_layer_type)
	
	if project.current_frame != last_frame:
		last_frame = project.current_frame
		_update_all_textures()


func prepare_layers_for_export(pack_orm: bool) -> void:
	var project := Global.current_project
	var selected := selected_layers[project.get_instance_id()]
	var export_layers: Array[BaseLayer] = []
	var export_frames: Array[Frame] = []
	var layers_to_export := {}
	
	if pack_orm:
		var orm := {}
		if selected.has("Albedo") and selected["Albedo"]:
			layers_to_export["Albedo"] = {
				"layer": selected["Albedo"],
				"pbr": albedo
			}
		if selected.has("Emission") and selected["Emission"]:
			layers_to_export["Emission"] = {
				"layer": selected["Emission"],
				"pbr": emission
			}
		if selected.has("Normal") and selected["Normal"]:
			layers_to_export["Normal"] = {
				"layer": selected["Normal"],
				"pbr": normal
			}
		if selected.has("Custom") and selected["Custom"]:
			layers_to_export["Custom"] = {
				"layer": selected["Custom"],
				"pbr": custom
			}
		if selected.has("AO") and selected["AO"]:
			orm["r"] = {
				"layer": selected["AO"],
				"pbr": ambient_occlusion
			}
		if selected.has("Roughness") and selected["Roughness"]:
			orm["g"] = {
				"layer": selected["Roughness"],
				"pbr": roughness
			}
		if selected.has("Metallic") and selected["Metallic"]:
			orm["b"] = {
				"layer": selected["Metallic"],
				"pbr": metallic
			}
		if not orm.is_empty():
			layers_to_export["ORM"] = orm
	else:
		for layer_name in selected.keys():
			var layer = selected[layer_name]
			if layer:
				layers_to_export[layer_name] = {
					"layer": layer,
					"pbr": pbr_lookup[layer_name]
				}
	
	if layers_to_export.is_empty():
		return
	
	var layer_index := 0
	for layer_name in layers_to_export.keys():
		var new_layer := PixelLayer.new(project, layer_name)
		new_layer.index = layer_index
		export_layers.append(new_layer)
		layer_index += 1
	
	for frame_index in range(project.frames.size()):
		var original_frame: Frame = project.frames[frame_index]
		var cels: Array[BaseCel] = []
		
		for layer_name in layers_to_export.keys():
			var layer = layers_to_export[layer_name]
			var image := ImageExtended.new()
			image.copy_from_custom(get_layer_pbr_image(layer, frame_index))
			var cel := PixelCel.new(image)
			cels.append(cel)
		
		export_frames.append(Frame.new(cels, original_frame.duration))
	
	project.layers = export_layers
	project.frames = export_frames


func toggle_bump(enabled: bool, serialize := true) -> void:
	var current_project_id := Global.current_project.get_instance_id()
	bump_enabled[current_project_id] = enabled
	bump_slider.editable = enabled
	normal.default_image = pbr_preview_mesh.default_bump if enabled else pbr_preview_mesh.default_normal
	Global.current_project.set_meta(&"PBRSettings", {
		"bump_enabled": bump_enabled[current_project_id],
		"bump_strength": bump_strength[current_project_id]
	})
	_update_texture(normal.option_button.selected, normal)


func set_bump_strength(value: float) -> void:
	var current_project_id := Global.current_project.get_instance_id()
	bump_strength[current_project_id] = value
	Global.current_project.set_meta(&"PBRSettings", {
		"bump_enabled": bump_enabled[current_project_id],
		"bump_strength": bump_strength[current_project_id]
	})
	_update_texture(normal.option_button.selected, normal)

func update_shader_options() -> void:
	# load all 'spatial' shaders as options of the OptionButton
	var import := ExtensionsApi.ImportAPI.new()
	var openSave := import.open_save_autoload()
	var shader_names := ["DefaultPBRShader"]
	for file_name in DirAccess.get_files_at(openSave.SHADERS_DIRECTORY):
		var file_path := openSave.SHADERS_DIRECTORY.path_join(file_name)
		var file := load(file_path)
		if file is Shader:
			var shader : Shader = file
			if shader.get_mode() == Shader.MODE_SPATIAL:
				var shader_name := file_path.get_file().get_basename()
				shader_names.append(shader_name)
	shader_option.item_count = len(shader_names)
	for i in range(shader_names.size()):
		shader_option.set_item_text(i, shader_names[i])
	
func set_shader(selected_index: int) -> void:
	var shader_name := shader_option.get_item_text(selected_index)
	print("Selected index ", selected_index)
	if selected_index <= 0:
		#var shaderMaterial : ShaderMaterial = material
		pbr_preview_mesh.material.shader = DEFAULT_SHADER
	else:
		var import := ExtensionsApi.ImportAPI.new()
		var openSave := import.open_save_autoload()
		var file_path := openSave.SHADERS_DIRECTORY.path_join(shader_name+".gdshader")
		#var file := load(file_path)
		# re-load the shader so changes made to the shader are updated
		var file := ResourceLoader.load(file_path, "Shader", ResourceLoader.CACHE_MODE_REPLACE)
		pbr_preview_mesh.material.shader = file

func _change_preview_mesh(type: PBRPreviewMesh.MeshType) -> void:
	pbr_preview_mesh.select_mesh(type)


func _update_preview_mesh_buttons() -> void:
	var is_cube := pbr_preview_mesh.selected_mesh == PBRPreviewMesh.MeshType.CUBE
	preview_plane_button.modulate.a = BUTTON_OFF_MODULATE if is_cube else BUTTON_ON_MODULATE
	preview_cube_button.modulate.a = BUTTON_DISABLED_MODULATE if pbr_preview_mesh.cube_disabled else BUTTON_ON_MODULATE if is_cube else BUTTON_OFF_MODULATE
	preview_cube_button.disabled = pbr_preview_mesh.cube_disabled


func _on_preview_mesh_changed() -> void:
	_update_preview_mesh_buttons()
	reset_camera()


func get_camera_mesh_offset() -> float:
	return -0.5 if pbr_preview_mesh.selected_mesh == PBRPreviewMesh.MeshType.PLANE else 0.0


func update_zoom_slider() -> void:
	preview_zoom_slider.value = remap(camera.position.z - get_camera_mesh_offset(), MIN_ZOOM_Z, MAX_ZOOM_Z, preview_zoom_slider.max_value, preview_zoom_slider.min_value)


func zoom_camera(dir: float) -> void:
	var offset := get_camera_mesh_offset()
	camera.position.z += dir * ZOOM_INCREMENT
	camera.position.z = clampf(camera.position.z, MIN_ZOOM_Z + offset, MAX_ZOOM_Z + offset)
	update_zoom_slider()


func zoom_camera_from_slider(slider_value: float) -> void:
	camera.position.z = remap(slider_value, preview_zoom_slider.max_value, preview_zoom_slider.min_value, MIN_ZOOM_Z, MAX_ZOOM_Z) + get_camera_mesh_offset()


func reset_camera() -> void:
	camera.position = initial_camera_pos
	camera.position.z += get_camera_mesh_offset()
	pbr_preview_mesh.position = Vector3.ZERO
	pbr_preview_mesh.rotation = Vector3.ZERO
	accumulated_preview_drag = Vector2.ZERO
	accumulated_preview_rotation = Vector2.ZERO
	update_zoom_slider()


func _preview_viewport_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("left_mouse"):
		rotating_preview = true
	elif event.is_action_pressed("pan"):
		dragging_preview = true
	elif event.is_action_pressed(&"zoom_in", false, true):
		zoom_camera(-1)
	elif event.is_action_pressed(&"zoom_out", false, true):
		zoom_camera(1)


func _input(event: InputEvent) -> void:
	var mouse_position := get_global_mouse_position()
	var delta_mouse := mouse_position - last_mouse_position
	
	if event.is_action_released("left_mouse"):
		rotating_preview = false
	if event.is_action_released("pan"):
		dragging_preview = false
	if rotating_preview:
		accumulated_preview_rotation += delta_mouse * ROTATION_SPEED
		var max_pitch := MAX_CUBE_PITCH if pbr_preview_mesh.selected_mesh == PBRPreviewMesh.MeshType.CUBE else MAX_PLANE_PITCH
		accumulated_preview_rotation.y = clampf(accumulated_preview_rotation.y, -max_pitch, max_pitch)
		pbr_preview_mesh.rotation = Vector3.ZERO
		pbr_preview_mesh.rotate_y(accumulated_preview_rotation.x)
		pbr_preview_mesh.rotate_x(accumulated_preview_rotation.y)
	if dragging_preview:
		accumulated_preview_drag += delta_mouse
		pbr_preview_mesh.position = camera.project_position(accumulated_preview_drag + preview_viewport.size * 0.5, camera.position.z)
	
	last_mouse_position = mouse_position
