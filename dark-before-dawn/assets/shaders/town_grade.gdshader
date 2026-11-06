shader_type canvas_item;

// 塔镇（安全区）的月光调色：
//   暖橙地面 -> 冷青灰石地，暗红砖地 -> 深蓝石板
//   保留木箱/木桌的暖棕色，让暖色只出现在道具和灯火上
//   叠一层很轻的屏幕暗角 + 顶部月光，和角斗场的暖色调区分开

uniform float floor_hue : hint_range(0.0, 1.0) = 0.56;
uniform float floor_saturation : hint_range(0.0, 1.0) = 0.20;
uniform float floor_value_dark : hint_range(0.0, 1.5) = 0.20;
uniform float floor_value_light : hint_range(0.0, 1.5) = 0.34;

uniform float wall_saturation : hint_range(0.0, 2.0) = 0.92;
uniform float wall_value : hint_range(0.0, 1.5) = 0.45;

uniform float brick_hue : hint_range(0.0, 1.0) = 0.62;
uniform float brick_saturation : hint_range(0.0, 1.0) = 0.28;
uniform float brick_value : hint_range(0.0, 1.5) = 0.22;

uniform float wood_value : hint_range(0.0, 1.5) = 0.70;
uniform float moonlight : hint_range(0.0, 0.3) = 0.07;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float vignette_start : hint_range(0.0, 2.0) = 0.55;
uniform float vignette_end : hint_range(0.0, 2.0) = 1.25;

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

	float warm_hue = smoothstep(0.030, 0.045, hsv.x) * (1.0 - smoothstep(0.130, 0.160, hsv.x));
	float saturated = smoothstep(0.30, 0.42, hsv.y);

	// 亮橙地面：压成青灰石板。亮度仍按原图明暗区分，保留地面细节。
	float floor_mask = warm_hue * saturated * smoothstep(0.72, 0.80, hsv.z);
	// 木箱 / 木桌等暗暖色道具：保留暖棕，只在夜里压暗一点
	float wood_mask = warm_hue * saturated * (1.0 - smoothstep(0.70, 0.78, hsv.z));
	// 石墙、淡蓝装饰
	float cool_mask = smoothstep(0.50, 0.55, hsv.x) * (1.0 - smoothstep(0.70, 0.75, hsv.x));
	// 场外暗红砖地
	float brick_mask = (smoothstep(0.930, 0.960, hsv.x) + (1.0 - smoothstep(0.020, 0.038, hsv.x)));
	brick_mask = clamp(brick_mask, 0.0, 1.0) * smoothstep(0.30, 0.46, hsv.y);

	vec3 stone_hsv = hsv;
	stone_hsv.x = floor_hue;
	stone_hsv.y = floor_saturation;
	stone_hsv.z = mix(floor_value_dark, floor_value_light, smoothstep(0.72, 1.0, hsv.z));
	hsv = mix(hsv, stone_hsv, floor_mask);

	vec3 wood_hsv = hsv;
	wood_hsv.y = clamp(hsv.y * 0.95, 0.0, 1.0);
	wood_hsv.z = hsv.z * wood_value;
	hsv = mix(hsv, wood_hsv, wood_mask);

	vec3 wall_hsv = hsv;
	wall_hsv.y = clamp(hsv.y * wall_saturation, 0.0, 1.0);
	wall_hsv.z = hsv.z * wall_value;
	hsv = mix(hsv, wall_hsv, cool_mask);

	vec3 brick_hsv = hsv;
	brick_hsv.x = brick_hue;
	brick_hsv.y = brick_saturation;
	brick_hsv.z = hsv.z * brick_value;
	hsv = mix(hsv, brick_hsv, brick_mask);

	// 顶部月光 + 屏幕暗角
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(screen_size.x / screen_size.y, 1.0);
	float d = length(p) * 1.30;
	float vignette = smoothstep(vignette_start, vignette_end, d);
	hsv.z *= 1.0 - vignette * vignette_strength;
	hsv.z *= 1.0 + (1.0 - SCREEN_UV.y) * moonlight;

	COLOR = vec4(hsv_to_rgb(hsv), tex.a);
}
