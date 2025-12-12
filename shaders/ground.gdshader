shader_type spatial;

uniform float density = 1.0;

uniform sampler2D heightmap;
uniform float heightmap_scale = 10.0f;
uniform vec3 base_color : source_color = vec3(0.0, 0.4, 0.2);
uniform vec3 tip_color : source_color = vec3(0.5, 0.5, 0.1);

varying vec3 vertex_world;

void vertex() {
	float heightmap_offset = (texture(heightmap, VERTEX.xz / vec2(textureSize(heightmap, 0))).x - 0.5) * heightmap_scale;
	VERTEX.y += heightmap_offset;
	vertex_world = VERTEX;
}

void fragment() {
	ALBEDO = mix(base_color*0.15, mix(base_color, tip_color, 0.5)*0.5, min(pow(length(vertex_world.xz - CAMERA_POSITION_WORLD.xz)*0.01, 2), 1.0));
}

void light() {
	float height_ratio = 0.9;
	
	float ao_for_density = mix(1.0, 0.25, density);
	float ao = mix(ao_for_density, 1.0, height_ratio*height_ratio);
	
	// create own diffuse factor which never reaches zero to simulate ambient
	// bounces
	float diffuse_factor = pow(2.0, dot(NORMAL, LIGHT)) / 4.0;
	DIFFUSE_LIGHT += diffuse_factor * ATTENUATION * LIGHT_COLOR;
	DIFFUSE_LIGHT *= ao;
}
