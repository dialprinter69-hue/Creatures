shader_type canvas_item;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a > 0.35 && base.b > base.r + 0.08 && base.b > 0.22) {
		float wobble = sin(TIME * 4.0 + UV.y * 80.0) * 0.004;
		float fall = 0.0;
		if (base.g > 0.45) {
			fall = fract(UV.y * 12.0 - TIME * 0.35) * 0.004;
		}
		COLOR = texture(TEXTURE, UV + vec2(wobble, fall));
	} else {
		COLOR = base;
	}
}
