shader_type canvas_item;
// 焚き火の炎と煙（0087）。参考の「ドット炎」の計算を1ドットずつ行う: 山の形の土台に上へ流れる2種類のノイズを重ねて
// 炎の濃さを出し、4色に分ける。火の大きさ 0〜1 でロウソク（根元が青い）から山火事（横に高低差、煙）まで。
// 四角は根元の真ん中から左右 192・上 144・下 96 ドット。炎と煙は画面上端に余白を残し、炎は丸太から横へ垂れる（0158）。時間・流れ・脈はコマ送り（12fps）で Campfire が渡す。

uniform float fire_size = 0.0;
uniform float top_dots = 144.0;
uniform float bottom_dots = 96.0;
uniform float log_half = 10.0;
// 丸太の下の端（根元からのドット）。丸太の幅の内側では、炎をここで切る。
uniform float log_bottom = 96.0;

const float DIP = 18.0;
const float DIP_AT = 20.0;
const float SIDE_SLOPE = 0.005;
const float WIDTH_MUL = 1.45;
const float DENS = 0.12;

uniform float t = 0.0;
uniform float scroll = 0.0;
uniform float pulse = 0.0;
// 金の帯と虹の帯の重み（0〜1。切り替えるときに寄せる）。
uniform float gold = 0.0;
uniform float rainbow = 0.0;

const vec2 DOTS = vec2(384.0, 240.0);
const vec2 ROOT = vec2(192.0, 144.0);
// 参考の絵の上での根元の位置。ノイズを参考と同じ所から取るため、座標をここへずらして計算する。
const float BASE = 116.0;
const float CENTER = 96.0;
const vec3 C0 = vec3(1.0, 0.949, 0.659);
const vec3 C1 = vec3(1.0, 0.773, 0.192);
const vec3 C2 = vec3(0.949, 0.463, 0.122);
const vec3 C3 = vec3(0.788, 0.212, 0.169);
const vec3 BLUE = vec3(0.290, 0.482, 0.847);
const vec3 SMOKE_LIGHT = vec3(0.227, 0.200, 0.259);
const vec3 SMOKE_DARK = vec3(0.169, 0.149, 0.204);

// 格子の番号を 1024 で巻き戻す。時間と流れが増え続けても sin の精度が落ちない（つなぎ目も周期どおりでなめらか）。
float hs(float x, float y) {
	return fract(sin(mod(x, 1024.0) * 127.1 + mod(y, 1024.0) * 311.7) * 43758.5453);
}

float N(float x, float y) {
	float i = floor(x);
	float j = floor(y);
	float a = x - i;
	float b = y - j;
	a = a * a * (3.0 - 2.0 * a);
	b = b * b * (3.0 - 2.0 * b);
	return (hs(i, j) * (1.0 - a) + hs(i + 1.0, j) * a) * (1.0 - b) + (hs(i, j + 1.0) * (1.0 - a) + hs(i + 1.0, j + 1.0) * a) * b;
}

vec3 rain(int i) {
	if (i == 0) return vec3(1.0, 0.231, 0.361);
	if (i == 1) return vec3(1.0, 0.604, 0.180);
	if (i == 2) return vec3(1.0, 0.914, 0.231);
	if (i == 3) return vec3(0.243, 0.910, 0.416);
	if (i == 4) return vec3(0.192, 0.839, 1.0);
	if (i == 5) return vec3(0.290, 0.420, 1.0);
	return vec3(0.753, 0.294, 1.0);
}

// 金の帯の3色: 金・白・濃い金。
vec3 shine(int i) {
	if (i == 0) return vec3(1.0, 0.776, 0.157);
	if (i == 1) return vec3(1.0, 0.965, 0.847);
	return vec3(0.878, 0.588, 0.102);
}

float lum(vec3 m) {
	return 0.299 * m.r + 0.587 * m.g + 0.114 * m.b;
}

// 参考の Rainbow Mode の掛け方: 白黒に寄せ（0.75）、b をオーバーレイし（1.0）、彩度を上げ（1.45）、b を少し足す（0.21）。
vec3 overlay(vec3 c, vec3 b) {
	vec3 w = c + 0.75 * (vec3(lum(c)) - c);
	vec3 m = mix(1.0 - 2.0 * (1.0 - w) * (1.0 - b), 2.0 * w * b, step(w, vec3(0.5)));
	float l = lum(m);
	return min(vec3(1.0), clamp(vec3(l) + (m - vec3(l)) * 1.45, 0.0, 1.0) + 0.21 * b);
}

// 斜めに流れる帯のどこにいるか（0〜1）。参考どおり 126 ドットで一回り。
float band(float x, float y) {
	return mod(floor((x + y * 0.6 + t * 60.0) / 126.0 * 128.0), 128.0) / 128.0;
}

vec3 tinted(vec3 c, float x, float y) {
	float q = band(x, y);
	vec3 out_color = c;
	if (gold > 0.0) {
		float p = q * 3.0;
		int i = int(floor(p));
		out_color = mix(out_color, overlay(c, mix(shine(i), shine((i + 1) % 3), p - float(i))), gold);
	}
	if (rainbow > 0.0) {
		float p = q * 7.0;
		int i = int(floor(p));
		out_color = mix(out_color, overlay(c, mix(rain(i), rain((i + 1) % 7), p - float(i))), rainbow);
	}
	return out_color;
}

void fragment() {
	vec2 at = floor(UV * DOTS) - ROOT;
	float x = at.x + CENTER;
	float y = at.y + BASE;
	float s = fire_size;
	float H = 10.0 * pow(9.5, s);
	float W = 3.0 * pow(40.0, s);
	float turb = 0.08 + 0.92 * clamp(s / 0.45, 0.0, 1.0);
	float wide = clamp((W - 25.0) / 45.0, 0.0, 1.0);
	W *= mix(1.0, WIDTH_MUL, wide);
	float smoke = clamp((s - 0.65) / 0.35, 0.0, 1.0) * 0.6;
	// 底の楕円に垂れ幅を足す。
	float D0 = min(14.0, max(3.0, W * 0.5));
	float D = min(D0, bottom_dots) + DIP;
	float hx = H * (1.0 - wide * 0.7 + wide * 0.7 * (0.2 + 1.6 * N(x / 17.0, t * 0.9)));
	float hx_max = top_dots / 1.2;
	float knee = 0.75 * hx_max;
	if (hx > knee) {
		hx = knee + (hx_max - knee) * (1.0 - exp(-(hx - knee) / (hx_max - knee)));
	}
	float u = max(0.0, (BASE - y) / hx);
	float k = y < BASE ? 0.0 : (y - BASE + 0.5) / (D * (1.0 + wide * (N(x / 11.0, t * 1.5) - 0.5) * 0.6) + 0.01);
	vec4 col = vec4(0.0);
	float side = max(0.0, abs(x + 0.5 - CENTER) - log_half);
	// 丸太の外では下の端を一度下げてから上げ、線より下は濃さを削って縁をギザギザに消す。
	float line_y = bottom_dots + DIP * (side / DIP_AT) * exp(1.0 - side / DIP_AT) - side * side * SIDE_SLOPE;
	float below = max(0.0, y - BASE - line_y);
	if (u <= 1.2 && k < 1.0 && y - BASE < (side > 0.0 ? bottom_dots + DIP : log_bottom)) {
		float w = W * pow(max(0.05, 1.0 - u * 0.82 * (1.0 - wide * 0.8)), 0.8) * (u < 0.1 ? 0.8 + u * 2.0 : 1.0) * sqrt(1.0 - k * k);
		float sway = (N(u * 3.0 - t * 3.0, 7.0) - 0.5) * 18.0 * u * min(1.0, W / 31.0) * turb;
		float d = abs(x + 0.5 - CENTER - sway) / w;
		if (d <= 1.6) {
			float n = (N(x / 8.0, (y + scroll) / 12.0) * 0.7 + N(x / 4.0, (y + scroll * 1.43) / 6.0) * 0.3 - 0.5) * turb;
			float v = (1.0 - pow(d, 2.0 + 4.0 * wide)) * 0.8 + n * (0.45 + u) * 2.0 - u * 0.72 + 0.12
				+ sin(pulse - u * 9.0 + wide * N(x / 23.0, 5.0) * 6.0) * 0.14 * u * turb - k * k * 0.6 - below * 0.1 + DENS * wide;
			vec3 c = vec3(-1.0);
			if (v > 0.84) c = C0;
			else if (v > 0.56) c = C1;
			else if (v > 0.31) c = C2;
			else if (v > 0.09) c = C3;
			if (c.r >= 0.0) {
				if (s < 0.12 && k > 0.2) c = BLUE;
				col = vec4(tinted(c, x, y), 1.0);
			}
		}
	}
	if (col.a == 0.0 && smoke > 0.0 && BASE - y <= top_dots && y < BASE - H * 0.4
			&& N(x / 15.0 + t * 0.4, (y + scroll * 0.35) / 13.0) * 0.8 + N(x / 6.0, (y + scroll * 0.5) / 6.0) * 0.2 > 0.8 - smoke * 0.35) {
		col = vec4(N(x / 7.0, (y + scroll * 0.35) / 7.0) > 0.5 ? SMOKE_LIGHT : SMOKE_DARK, 1.0);
	}
	COLOR = col;
}
