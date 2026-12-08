shader_type canvas_item;
render_mode unshaded;

uniform sampler2D sampled_texture : source_color;

void fragment() {
	COLOR = vec4(texture(sampled_texture, UV).xyz, COLOR.a);
}
