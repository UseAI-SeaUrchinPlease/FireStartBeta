shader_type canvas_item;
render_mode blend_add;
// カードの形（枠の絵の不透明な所）の中だけに、左下から右上へ走る光の帯を描く。
uniform float progress = 0.0;
const float wide = 14.0;
const float wide_alpha = 0.35;
const float thin = 2.0;
const float thin_alpha = 0.6;
const float gap = 6.0;
const vec2 SIZE = vec2(80.0, 136.0);

void fragment() {
	vec2 p = floor(UV * SIZE);
	float s = p.x - p.y;
	float travel = SIZE.x + SIZE.y + wide + gap + thin + 8.0;
	float head = -SIZE.y - 4.0 + progress * travel;
	float a = 0.0;
	if (s <= head && s > head - wide) a = wide_alpha;
	float t = head - wide - gap;
	if (thin > 0.0 && s <= t && s > t - thin) a = thin_alpha;
	float mask = texture(TEXTURE, UV).a;
	COLOR = vec4(vec3(1.0) * a * mask, 1.0);
}
