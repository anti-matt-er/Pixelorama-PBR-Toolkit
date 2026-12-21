@tool
class_name PBRPreviewMesh
extends MeshInstance3D


enum MeshType {PLANE, CUBE}

@onready var material: ShaderMaterial = material_override
@onready var albedo := ImageTexture.new()
@onready var metallic := ImageTexture.new()
@onready var roughness := ImageTexture.new()
@onready var emission := ImageTexture.new()
@onready var ambient_occlusion := ImageTexture.new()
@onready var normal := ImageTexture.new()
@onready var custom := ImageTexture.new()

@export_storage var plane_mesh: Mesh
@export_storage var cube_mesh: Mesh

@export_tool_button("Regenerate meshes") var _rm = regenerate_meshes

var default_albedo: Image
var default_metallic: Image
var default_roughness: Image
var default_emission: Image
var default_ambient_occlusion: Image
var default_normal: Image
var default_bump: Image
var default_custom: Image
var selected_mesh := MeshType.CUBE
var cube_disabled := false
var previous_size := Vector2.ZERO

signal mesh_changed()


func _ready() -> void:
	if Engine.is_editor_hint():
		generate_cube_mesh()
		generate_plane_mesh()
		mesh = cube_mesh
		return
	
	var white_image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	white_image.set_pixel(0, 0, Color.WHITE)
	var black_image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	black_image.set_pixel(0, 0, Color.BLACK)
	var gray_50_image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	gray_50_image.set_pixel(0, 0, Color(0.5, 0.5, 0.5))
	var normal_image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	normal_image.set_pixel(0, 0, Color(0.5, 0.5, 1.0))
	
	default_albedo = white_image
	default_metallic = black_image
	default_roughness = white_image
	default_emission = black_image
	default_ambient_occlusion = white_image
	default_normal = normal_image
	default_bump = gray_50_image
	default_custom = black_image
	
	albedo.set_image(default_albedo)
	metallic.set_image(default_metallic)
	roughness.set_image(default_roughness)
	emission.set_image(default_emission)
	ambient_occlusion.set_image(default_ambient_occlusion)
	normal.set_image(default_normal)
	custom.set_image(default_custom)
	
	material.set_shader_parameter("albedo_texture", albedo)
	material.set_shader_parameter("metallic_texture", metallic)
	material.set_shader_parameter("roughness_texture", roughness)
	material.set_shader_parameter("emission_texture", emission)
	material.set_shader_parameter("ao_texture", ambient_occlusion)
	material.set_shader_parameter("normal_texture", normal)
	material.set_shader_parameter("custom_texture", custom)
	
	albedo.changed.connect(check_alpha)


func check_alpha() -> void:
	#material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if albedo.has_alpha() else BaseMaterial3D.TRANSPARENCY_DISABLED
	pass


func generate_plane_mesh() -> void:
	if plane_mesh:
		return
	
	plane_mesh = ArrayMesh.new()
	
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var s = 0.5 # Extents for unit-size plane
	
	var face = [
		Vector3(-s, s, 0.0),
		Vector3(s, s, 0.0),
		Vector3(s, -s, 0.0),
		Vector3(-s, -s, 0.0)
	]
	
	var uvs = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

	surface.set_normal(Vector3.BACK)
	
	surface.set_uv(uvs[0])
	surface.add_vertex(face[0])
	surface.set_uv(uvs[1])
	surface.add_vertex(face[1])
	surface.set_uv(uvs[2])
	surface.add_vertex(face[2])
	
	surface.set_uv(uvs[0])
	surface.add_vertex(face[0])
	surface.set_uv(uvs[2])
	surface.add_vertex(face[2])
	surface.set_uv(uvs[3])
	surface.add_vertex(face[3])

	surface.index()
	surface.generate_tangents()
	surface.commit(plane_mesh)


func generate_cube_mesh() -> void:
	if cube_mesh:
		return
		
	cube_mesh = ArrayMesh.new()
	
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var s = 0.5 # Extents for unit-size cube
	
	var faces = [
		[Vector3.BACK,    Vector3(-s,  s,  s), Vector3( s,  s,  s), Vector3( s, -s,  s), Vector3(-s, -s,  s)], # Front
		[Vector3.FORWARD, Vector3( s,  s, -s), Vector3(-s,  s, -s), Vector3(-s, -s, -s), Vector3( s, -s, -s)], # Back
		[Vector3.UP,      Vector3(-s,  s, -s), Vector3( s,  s, -s), Vector3( s,  s,  s), Vector3(-s,  s,  s)], # Top
		[Vector3.DOWN,    Vector3(-s, -s,  s), Vector3( s, -s,  s), Vector3( s, -s, -s), Vector3(-s, -s, -s)], # Bottom
		[Vector3.RIGHT,   Vector3( s,  s,  s), Vector3( s,  s, -s), Vector3( s, -s, -s), Vector3( s, -s,  s)], # Right
		[Vector3.LEFT,    Vector3(-s,  s, -s), Vector3(-s,  s,  s), Vector3(-s, -s,  s), Vector3(-s, -s, -s)], # Left
	]
	
	var uvs = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

	for face in faces:
		var face_normal = face[0]
		surface.set_normal(face_normal)
		
		surface.set_uv(uvs[0])
		surface.add_vertex(face[1])
		surface.set_uv(uvs[1])
		surface.add_vertex(face[2])
		surface.set_uv(uvs[2])
		surface.add_vertex(face[3])
		
		surface.set_uv(uvs[0])
		surface.add_vertex(face[1])
		surface.set_uv(uvs[2])
		surface.add_vertex(face[3])
		surface.set_uv(uvs[3])
		surface.add_vertex(face[4])

	surface.index()
	surface.generate_tangents()
	surface.commit(cube_mesh)


func regenerate_meshes() -> void:
	cube_mesh = null
	plane_mesh = null
	generate_cube_mesh()
	generate_plane_mesh()
	mesh = cube_mesh


func select_mesh(type: MeshType) -> void:
	if selected_mesh == type:
		return
	
	selected_mesh = type
	
	match type:
		MeshType.PLANE:
			mesh = plane_mesh
			#material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.set_shader_parameter("cull_mode", 0);
		MeshType.CUBE:
			mesh = cube_mesh
			#material.cull_mode = BaseMaterial3D.CULL_BACK
			material.set_shader_parameter("cull_mode", 1);
	
	mesh_changed.emit()


func resize(size: Vector2) -> void:
	if size.is_equal_approx(previous_size):
		return
	
	var aspect = size.aspect()
	
	cube_disabled = !is_equal_approx(aspect, 1.0)
	
	if cube_disabled:
		select_mesh(MeshType.PLANE)
	else:
		select_mesh(MeshType.CUBE)
	
	scale.x = aspect
	previous_size = size
