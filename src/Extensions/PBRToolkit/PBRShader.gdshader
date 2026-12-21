shader_type spatial;
render_mode cull_disabled; // disable culling, but manually do in fragment shader if needed

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform sampler2D metallic_texture : hint_default_black, filter_nearest;
uniform sampler2D roughness_texture : hint_default_black, filter_nearest;
uniform sampler2D emission_texture : hint_default_black, filter_nearest;
uniform sampler2D ao_texture : hint_default_white, filter_nearest;
uniform sampler2D normal_texture : hint_normal, filter_nearest;
uniform sampler2D custom_texture : hint_default_transparent, filter_nearest;

// "Disabled" for plane, "Back" for cube
uniform int cull_mode : hint_enum("Diabled", "Back", "Front") = 1;

void vertex() {
	// Called for every vertex the material is visible on.
}

void fragment() {
	// do manual culling because we can't switch the render_mode without creating a new shader
	if ((cull_mode == 1 && !FRONT_FACING) || (cull_mode == 2 && FRONT_FACING))
	{
		discard;
	}

	
	vec4 a = texture(albedo_texture, UV);
	ALBEDO = a.rgb;
	ALPHA = a.a;
	
	// just use the red channel for metallic, roughness and AO, as they should be greyscale anyways
	METALLIC = texture(metallic_texture, UV).r;
	ROUGHNESS = texture(roughness_texture, UV).r;
	AO = texture(ao_texture, UV).r;
	
	EMISSION = texture(emission_texture, UV).rgb;

	NORMAL_MAP = texture(normal_texture, UV).rgb;
	
	// unused, may be used for custom shaders
	vec4 custom_color = texture(custom_texture, UV);
		
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
