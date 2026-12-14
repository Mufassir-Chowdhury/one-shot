shader_type canvas_item;
// Filmic screen pass: soft bloom on practical lights, a gentle tone curve
// with warm highlights and cool shadows, animated grain, vignette, and
// chromatic aberration that only appears on impacts.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 0.0;
uniform float bloom = 0.45;
uniform float hue_kick = 0.0;
uniform float impact = 0.0;
uniform float saturation = 1.0;
uniform float grain = 0.045;
uniform vec3 tint = vec3(1.0, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float ab = aberration * 0.003 * length(d);
	vec3 col;
	col.r = texture(screen_tex, uv + d * ab * 4.0).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - d * ab * 4.0).b;
	// bloom: only what is genuinely bright
	vec3 glow = textureLod(screen_tex, uv, 2.0).rgb * 0.5 + textureLod(screen_tex, uv, 3.5).rgb * 0.5;
	col += max(glow - 0.42, vec3(0.0)) * bloom;
	// tone: lift blacks a touch toward blue, roll highlights warm
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadows = vec3(0.92, 0.97, 1.08);
	vec3 highs = vec3(1.06, 1.0, 0.92);
	col *= mix(shadows, highs, smoothstep(0.15, 0.75, l));
	col = mix(vec3(l), col, saturation);
	col = col * (1.0 + col * 0.08) / (1.0 + col * 0.12);
	col *= tint;
	col = mix(col, col.gbr, hue_kick);
	// impact frame: the picture collapses to ink, bone and blood for a beat
	if (impact > 0.5) {
		float li = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 duo = mix(vec3(0.025, 0.01, 0.02), vec3(1.0, 0.95, 0.88), smoothstep(0.6, 0.72, li));
		float red = smoothstep(0.18, 0.35, col.r - max(col.g, col.b) * 1.3);
		col = mix(duo, vec3(0.85, 0.03, 0.08), red);
	}
	float vig = smoothstep(1.0, 0.32, length(d * vec2(1.0, 1.2)));
	col *= mix(0.6, 1.0, vig);
	col += (hash(FRAGCOORD.xy + fract(TIME) * 97.0) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
