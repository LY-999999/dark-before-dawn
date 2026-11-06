shader_type canvas_item;

// 角斗场黄昏调色：把地图的亮橙地面压成琥珀色、淡蓝石墙调成青灰蓝，
// 再叠一层屏幕暗角和很轻的暖光呼吸。只改颜色，不碰像素形状。

uniform float floor_hue_dark : hint_range(0.0, 1.0) = 0.038;
uniform float floor_hue_light : hint_range(0.0, 1.0) = 0.068;
uniform float floor_saturation : hint_range(0.0, 2.0) = 1.12;
uniform float floor_value : hint_range(0.0, 1.5) = 0.90;

uniform float wall_saturation : hint_range(0.0, 2.0) = 0.95;
uniform float wall_value : hint_range(0.0, 1.5) = 0.98;

uniform float brick_saturation : hint_range(0.0, 2.0) = 1.05;
uniform float brick_value : hint_range(0.0, 1.5) = 0.62;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.30;
uniform float vignette_start : hint_range(0.0, 2.0) = 0.45;
uniform float vignette_end : hint_range(0.0, 2.0) = 1.15;
uniform float center_boost : hint_range(0.0, 0.3) = 0.05;
uniform float flicker_amount : hint_range(0.0, 0.1) = 0.008;

vec3 rgb_to_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 rgb = clamp(abs(mod(c.x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return c.z * mix(vec3(1.0), rgb, c.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 hsv = rgb_to_hsv(tex.rgb);

	// 地面：暖橙（色相 0.03~0.14，饱和度较高）
	float warm = smoothstep(0.030, 0.045, hsv.x) * (1.0 - smoothstep(0.130, 0.160, hsv.x));
	warm *= smoothstep(0.28, 0.42, hsv.y);

	// 石墙与地面上的淡蓝装饰：冷色（色相 0.52~0.70）
	float cool = smoothstep(0.520, 0.560, hsv.x) * (1.0 - smoothstep(0.690, 0.730, hsv.x));

	// 场外的暗红砖地 / 墙缝：色相贴近 0 的低亮度暗红
	float brick = smoothstep(0.930, 0.960, hsv.x) + (1.0 - smoothstep(0.020, 0.038, hsv.x));
	brick = clamp(brick, 0.0, 1.0) * smoothstep(0.30, 0.46, hsv.y);

	vec3 warm_hsv = hsv;
	warm_hsv.x = mix(floor_hue_dark, floor_hue_light, smoothstep(0.50, 1.0, hsv.z));
	warm_hsv.y = clamp(hsv.y * floor_saturation, 0.0, 0.95);
	warm_hsv.z = hsv.z * floor_value;
	hsv = mix(hsv, warm_hsv, warm);

	vec3 cool_hsv = hsv;
	cool_hsv.y = clamp(hsv.y * wall_saturation, 0.0, 1.0);
	cool_hsv.z = hsv.z * wall_value;
	hsv = mix(hsv, cool_hsv, cool);

	vec3 brick_hsv = hsv;
	brick_hsv.y = clamp(hsv.y * brick_saturation, 0.0, 1.0);
	brick_hsv.z = hsv.z * brick_value;
	hsv = mix(hsv, brick_hsv, brick);

	// 屏幕空间暗角：把注意力收到场地中央，同时压住地图外沿
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(screen_size.x / screen_size.y, 1.0);
	float d = length(p) * 1.35;
	float vignette = smoothstep(vignette_start, vignette_end, d);
	hsv.z *= 1.0 - vignette * vignette_strength;

	// 中央暖光 + 极轻微的火光呼吸
	float center = 1.0 - smoothstep(0.0, 0.95, d);
	hsv.z *= 1.0 + center * center_boost;
	hsv.z *= 1.0 + (sin(TIME * 1.7) * 0.7 + sin(TIME * 4.3) * 0.3) * flicker_amount;

	COLOR = vec4(hsv_to_rgb(hsv), tex.a);
}
