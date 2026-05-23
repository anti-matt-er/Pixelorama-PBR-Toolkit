extends Export


var PBRExport


func _load_pbr_export_global() -> void:
	if PBRExport == null:
		PBRExport = Global.get_node("/root/PBRExport")


func export_processed_images(
	ignore_overwrites: bool, export_dialog: ConfirmationDialog, project := Global.current_project
) -> bool:
	_load_pbr_export_global()
	PBRExport.pre_export(project)
	var result = await super(ignore_overwrites, export_dialog, project)
	PBRExport.post_export(project)
	
	return result


func _create_export_path(
	multifile: bool, project: Project, frame := 0, layer := -1, actual_frame_index := 0
) -> String:
	_load_pbr_export_global()
	if not multifile or layer == -1 or not PBRExport.pbr_enabled:
		return super(multifile, project, frame, layer, actual_frame_index)
	
	# Append the PBR layer name to the project file name then use the orignal
	# function to process the name as if it weren't split by layers
	var original_file_name := project.file_name
	project.file_name += "_" + project.layers[layer].name.to_lower()
	multifile = project.frames.size() > 1
	var path := super(project.frames.size() > 1, project, frame, -1, actual_frame_index)
	project.file_name = original_file_name
	
	return path
