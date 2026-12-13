shader_type canvas_item;
// Screen pass: neon bloom, chromatic aberration, scanlines, vignette.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 1.0;
uniform float bloom = 0.55;
uniform float hue_kick = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float ab = aberration * 0.0035 * length(d);
	vec3 col;
	col.r = texture(screen_tex, uv + d * ab * 4.0).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - d * ab * 4.0).b;
	vec3 glow = textureLod(screen_tex, uv, 2.5).rgb + textureLod(screen_tex, uv, 4.0).rgb;
	col += max(glow * 0.5 - 0.18, vec3(0.0)) * bloom;
	col = mix(col, col.gbr, hue_kick);
	float scan = 0.93 + 0.07 * sin(FRAGCOORD.y * 3.14159);
	float vig = smoothstep(0.95, 0.3, length(d * vec2(1.0, 1.15)));
	col *= scan * mix(0.5, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
