shader_type canvas_item;
// Vignette merah saat HP rendah. intensity 0..1 diatur BattleUI (LOW_HP_* di battle_ui.gd).
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.0, 0.02, 1.0);
uniform float pulse_speed = 3.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.5;
	float d = length(uv);
	float edge = smoothstep(0.32, 0.9, d);
	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed);
	COLOR = vec4(tint.rgb, edge * intensity * pulse);
}
