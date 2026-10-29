shader_type canvas_item;

// 「影子」的剪影效果：漆黑本体 + 暗红眼睛 + 外圈薄红色描边
uniform vec3 body_color : source_color = vec3(0.05, 0.04, 0.07);
uniform vec3 eye_color : source_color = vec3(0.62, 0.06, 0.10);
uniform vec3 outline_color : source_color = vec3(0.78, 0.12, 0.18);
uniform float outline_width : hint_range(0.0, 3.0) = 1.0;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
	vec4 tex = texture(TEXTURE, UV);
	float alpha = tex.a;

	// 周围的不透明度（用来画一圈描边）
	float neighbor = 0.0;
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + px).a);
	neighbor = max(neighbor, texture(TEXTURE, UV - px).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);

	// 眼睛：各套皮肤里都是暗藏青 (38,43,68)，用这个特征挑出来点成暗红
	float brightness = max(tex.r, max(tex.g, tex.b));
	bool is_eye = tex.b > tex.r + 0.06 && tex.b > tex.g + 0.06 && brightness < 0.35;
	vec3 body = is_eye ? eye_color : body_color;

	vec4 fill = vec4(body, alpha);
	vec4 rim = vec4(outline_color, neighbor);
	COLOR = mix(rim, fill, step(0.5, alpha));
}
