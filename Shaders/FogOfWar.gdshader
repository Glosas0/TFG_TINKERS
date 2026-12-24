
shader_type canvas_item;

uniform float fog_speed = 0.06;
uniform float fog_scale = 0.003;
uniform float fog_variation = 0.48;

uniform vec3 fog_light: source_color = vec3(0.48, 0.49, 0.49);
uniform vec3 fog_mid: source_color = vec3(0.23, 0.25, 0.27);
uniform vec3 fog_dark: source_color = vec3(0.12, 0.14, 0.16);

varying vec2 world_position;

float random_value(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_value(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);

    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    float a = random_value(i);
    float b = random_value(i + vec2(1.0, 0.0));
    float c = random_value(i + vec2(0.0, 1.0));
    float d = random_value(i + vec2(1.0, 1.0));

    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float value = 0.0;
    float amplitude = 0.5;

    for (int i = 0; i < 6; i++) {
        value += noise_value(p) * amplitude;
        p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.0;
        amplitude *= 0.5;
    }

    return value;
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}



void fragment() {
    float t = TIME * fog_speed;

    // Bloques de pixel art.
    vec2 pixel_position = floor(world_position / 8.0) * 8.0;
    vec2 p = pixel_position * fog_scale;

    // Movimiento lento y continuo.
    vec2 movement = vec2(t, t * 0.35);

    // Dos escalas de ruido para crear formas sinuosas.
    float broad = fbm(p + movement);
    float detail = fbm(p * 0.45 + movement * 0.65);

    float clouds = broad * 0.75 + detail * 0.25;

    // Variaciones de color muy suaves.
    float tone = smoothstep(0.25, 0.75, clouds);

    vec3 fog_color = mix(fog_dark, fog_mid, tone);
    fog_color = mix(fog_color, fog_light, smoothstep(0.55, 0.95, tone) * 0.45);

    // Densidad más homogénea.
    float density = mix(
        0.88,
        1.0,
        smoothstep(0.2, 0.8, clouds)
    );

    COLOR.rgb = fog_color;
    COLOR.a *= density;
}
