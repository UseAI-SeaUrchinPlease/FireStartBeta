shader_type canvas_item;
// 光は足し算で重ねる（カードの上でも暗い輪にならない）。
render_mode blend_add;
// PRAY のレア度の光をドット絵で描く。焚き火と同じく座標を floor でドットにそろえ、1ドットごとに濃さを足し合わせ、
// 透明を含む5段の色と不透明度に分ける。段の境目は 4×4 の Bayer の網点でつなぐ。なめらかなぼかしは使わない。

uniform vec2 center;
// ローカル座標での1ドットの大きさ。カードのドットに合わせる。
uniform float dot_size = 2.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
// 丸い光（半径, 真ん中の濃さ, 外への落ち方の指数）。
uniform vec3 disks[3];
// 光線（本数, 長い光線の先, 短い光線の先, 根元）と（根元の太さ, 濃さ, 角度, -）。先と根元は真ん中からの距離。
uniform vec4 rays;
uniform vec4 ray_style;
uniform vec4 inner;
uniform vec4 inner_style;
// 輪（半径, 太さのドット数, 濃さ, -）。
uniform vec4 rings[2];
// 真ん中から右へこの距離より先には、光線と輪を出さない（大写しの説明の文の下に入れない）。
uniform float cap = 1000000.0;
// 粒（真ん中からの x, y, 腕のドット数, 出すなら 1）。
uniform vec4 sparks[16];

const float DITHER = 0.6;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float ray_heat(vec2 p, vec4 shape, vec4 style) {
	if (shape.x < 1.0) {
		return 0.0;
	}
	float r = length(p);
	float sector = TAU / shape.x;
	float a = atan(p.y, p.x) - style.z;
	float idx = round(a / sector);
	float off = a - idx * sector;
	float tip = mod(idx, 2.0) < 0.5 ? shape.y : shape.z;
	// 右へ向く光線は、先が cap を越えない長さにする。
	float c = cos(style.z + idx * sector);
	if (c > 0.05) {
		tip = min(tip, cap / c);
	}
	if (tip <= shape.w || r < shape.w || r > tip) {
		return 0.0;
	}
	float along = (r - shape.w) / (tip - shape.w);
	float profile = sqrt(max(1.0 - along * along, 0.0));
	float half_w = max(style.x * 0.5 * profile, dot_size * 1.2);
	// 丸い形では、先を半円で閉じる（1.2 ドットの太さが急に切れない）。
	if (r > tip - half_w) {
		float back = tip - half_w;
		if (length(vec2(r - back, r * sin(off))) > half_w) {
			return 0.0;
		}
	}
	float perp = abs(r * sin(off));
	if (perp > half_w) {
		return 0.0;
	}
	return style.y * (1.0 - 0.55 * along) * (1.0 - 0.35 * perp / half_w);
}

void fragment() {
	vec2 d = floor((local - center) / dot_size);
	vec2 p = (d + 0.5) * dot_size;
	float r = length(p);
	float h = 0.0;
	for (int i = 0; i < 3; i++) {
		if (disks[i].x > 0.0) {
			h += disks[i].y * pow(clamp(1.0 - r / disks[i].x, 0.0, 1.0), disks[i].z);
		}
	}
	h += max(ray_heat(p, rays, ray_style), ray_heat(p, inner, inner_style));
	ivec2 cell = ivec2(mod(d, 4.0));
	float b = (BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0;
	int k = clamp(int(floor(h * 4.0 + 0.5 + (b - 0.5) * DITHER)), 0, 4);
	// 輪は網点にせず、途切れない1本の線のまま段で薄くする。
	float side = clamp((cap - p.x) / 24.0, 0.0, 1.0);
	for (int i = 0; i < 2; i++) {
		if (rings[i].z > 0.0 && side > 0.0 && abs(r - rings[i].x) / dot_size <= max(rings[i].y * 0.5, 0.5)) {
			k = max(k, clamp(int(round(rings[i].z * 4.0)), 0, 4));
		}
	}
	vec4 col = vec4(0.0);
	if (k == 1) col = vec4(tint.rgb * 0.7, 0.2);
	else if (k == 2) col = vec4(tint.rgb, 0.35);
	else if (k == 3) col = vec4(mix(tint.rgb, vec3(1.0), 0.35), 0.55);
	else if (k == 4) col = vec4(mix(tint.rgb, vec3(1.0), 0.75), 0.8);
	// 粒は十字: 真ん中の1ドットが白、腕がレア度の色。
	for (int i = 0; i < 16; i++) {
		if (sparks[i].w <= 0.0) {
			continue;
		}
		vec2 q = abs(d - floor(sparks[i].xy / dot_size));
		if (q.x + q.y < 0.5) {
			col = vec4(1.0);
		} else if ((q.x < 0.5 && q.y <= sparks[i].z) || (q.y < 0.5 && q.x <= sparks[i].z)) {
			col = vec4(mix(tint.rgb, vec3(1.0), 0.35), 1.0);
		}
	}
	COLOR = vec4(col.rgb, col.a * strength);
}
