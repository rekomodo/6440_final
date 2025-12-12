shader_type spatial;

render_mode cull_disabled;

uniform float normal_curve_factor : hint_range(0.0, 0.5) = 0.3;
uniform float density : hint_range(0.0, 1.0) = 1.0;

uniform vec3 base_color : source_color = vec3(0.0, 0.4, 0.2);
uniform vec3 tip_color : source_color = vec3(0.5, 0.5, 0.1);

//uniform float wind_angle : hint_range(0, TAU) = 0.0;
uniform float wind_speed : hint_range(0.0, 10.0) = 1.0;
uniform sampler2D wind_noise;
uniform sampler2D clump_noise;

uniform sampler2D heightmap;
uniform float heightmap_scale = 10.0f;

// referenced https://github.com/2Retr0/GodotGrass?tab=readme-ov-file

// Source: https://www.shadertoy.com/view/Xt3cDn
float hash12(vec2 x) {
	uvec2 p = floatBitsToUint(x);
    p = 1103515245U * ((p >> 1U) ^ (p.yx));
    uint h32 = 1103515245U*((p.x) ^ (p.y >> 3U));
    uint n = h32 ^ (h32 >> 16U);
    return float(n) * (1.0 / float(0xffffffffU));
}

float ease_in_quad(float u){
	return u * u;
}

// https://easings.net/#easeInQuart
float ease_in_quart(float u) {
	return u * u * u * u;
}

// https://math.libretexts.org/Bookshelves/Applied_Mathematics/Mathematics_for_Game_Developers_(Burzynski)/04%3A_Matrices/4.06%3A_Rotation_Matrices_in_3-Dimensions
mat3 rotateY(float theta) {
	return mat3(
		vec3(cos(theta),0,-sin(theta)),
		vec3(0, 1, 0),
		vec3(sin(theta),0, cos(theta))
	);
}

mat3 rotateX(float theta) {
  return mat3(
		vec3(1,0,0),
		vec3(0,cos(theta),sin(theta)),
		vec3(0,-sin(theta),cos(theta))
	);
}

mat4 modelview_inverse(mat4 modelview_matrix) {
	mat3 rotation_inv = transpose(mat3(modelview_matrix));
	mat4 modelview_inv = mat4(rotation_inv);
	modelview_inv[3] = vec4(-(rotation_inv * modelview_matrix[3].xyz), 1.0);
	return modelview_inv;
}

varying vec3 normal_left;
varying vec3 normal_right;

void vertex() {
	float height_ratio = 1.0 - UV.y;
	float blade_hash_0 = hash12(NODE_POSITION_WORLD.xz);
	float blade_hash_1 = hash12(-NODE_POSITION_WORLD.xz);
	float clump_factor = texture(clump_noise, NODE_POSITION_WORLD.zx*0.075).r;
	vec3 camera_offset = NODE_POSITION_WORLD - CAMERA_POSITION_WORLD;

	/// GRASS VARIATION
	float mix_factor = mix(blade_hash_0, clump_factor, 0.8);
	float width_offset = mix(0.2, 0.5, mix_factor);
	VERTEX.x *= width_offset; // TODO: PARAMETRIZE
	// TODO: make blades thicker with camera distance
	
	float height_offset = mix(0.5, 2.0, mix_factor);
	VERTEX.y *= height_offset;
	
	vec3 vertex_model = VERTEX; // store for view-space thickening

	/// WIND - DIRECTION
	vec2 sample_pos = vec2(TIME)*wind_speed*0.005 + NODE_POSITION_WORLD.xz/wind_speed*0.005;
	float wind_angle = mix(0.0, PI/2.0, texture(wind_noise, sample_pos).r);

	/// WIND - ROTATE
	float blade_rotate = (clump_factor/3.0 + mix(-0.15, 0.15, blade_hash_0))*TAU;
	float wind_strength = texture(wind_noise, sample_pos).r * 0.8;
	mat3 grass_rotate = rotateY(mix(blade_rotate, wind_angle, wind_strength));
	
	/// WIND - BEND
	// can swap out for bezier curve model
	float bend_angle = mix(0.10, 0.2 * mix_factor, height_ratio)*PI*height_ratio;
	
	float wind_noise_sample_bend = texture(wind_noise, vec2(TIME + ease_in_quad(height_ratio) * 0.25)*0.05 + NODE_POSITION_WORLD.xz/wind_speed*0.005).r;
	float wind_strength_bend = mix(0.25, 1.0, wind_noise_sample_bend);
	wind_strength_bend *= wind_strength_bend;
	wind_strength_bend *= mix(0.1, 0.1 + 0.4*blade_hash_0, clump_factor) * wind_speed;
	bend_angle += mix(0, PI, wind_strength_bend);
	mat3 grass_bend = rotateX(bend_angle);
	
	mat3 grass_matrix = grass_rotate * grass_bend;
	VERTEX = grass_matrix * VERTEX;
	NORMAL = grass_matrix * NORMAL;
	
	/// HACKY ROUNDED NORMALS
	normal_left = rotateY(PI * normal_curve_factor) * NORMAL;
	normal_right = rotateY(PI * -normal_curve_factor) * NORMAL;
	
	float heightmap_offset = (texture(heightmap, NODE_POSITION_WORLD.xz / vec2(textureSize(heightmap, 0))).x - 0.5) * heightmap_scale;
	VERTEX.y += heightmap_offset;
}

void fragment() {
	float fog_factor = exp(-length(VERTEX)*0.040);
	
	float height_ratio = 1.0 - UV.y;
	float width_ratio = UV.x;
	// TODO: custom color curves
	ALBEDO = mix(base_color, tip_color, ease_in_quad(height_ratio));
	
	 //make color uniform when grass is farther
	ALBEDO = mix((base_color + tip_color)*0.25, ALBEDO, fog_factor);

	/// HACKY ROUNDED NORMALS
	float normal_mix_factor = width_ratio;
	NORMAL = mix(normal_left, normal_right, normal_mix_factor);
}

void light() {
	float height_ratio = 1.0 - UV.y;
	
	float ao_for_density = mix(1.0, 0.25, density);
	float ao = mix(ao_for_density, 1.0, ease_in_quad(height_ratio));
	
	// create own diffuse factor which never reaches zero to simulate ambient
	// bounces
	float diffuse_factor = pow(2.0, dot(NORMAL, LIGHT) - 2.0);
	DIFFUSE_LIGHT = diffuse_factor * ATTENUATION * LIGHT_COLOR;
	DIFFUSE_LIGHT *= ao;
}
