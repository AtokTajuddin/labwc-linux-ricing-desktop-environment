// =====================================================================
//  aurora.glsl — gelombang warna bergerak pelan di area kosong
//  Sengaja dibuat tipis supaya teks tetap terbaca.
//  Aktifkan lewat baris custom-shader di ~/.config/ghostty/config
// =====================================================================

#define AURORA_STRENGTH 0.10   // kepekatan warna (naikkan kalau mau ramai)
#define AURORA_SPEED    0.08   // kecepatan gerak
#define AURORA_SCALE    2.5    // besar gelombang

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// noise halus tanpa tekstur
float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * noise(p);
        p *= 2.02;
        amp *= 0.5;
    }
    return v;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 src = texture(iChannel0, uv);

    // Koordinat dengan aspect ratio benar
    vec2 p = uv * AURORA_SCALE;
    p.x *= iResolution.x / iResolution.y;

    float t = iTime * AURORA_SPEED;
    float n1 = fbm(p + vec2(t, t * 0.6));
    float n2 = fbm(p * 1.7 - vec2(t * 0.8, t * 0.3));

    // Dua warna dicampur mengikuti noise (ungu -> biru -> teal)
    vec3 c1 = vec3(0.55, 0.35, 0.95);
    vec3 c2 = vec3(0.25, 0.70, 0.90);
    vec3 aurora = mix(c1, c2, smoothstep(0.3, 0.8, n2));

    // Pita cahaya, bukan kabut rata
    float band = smoothstep(0.45, 0.85, n1) * (0.4 + 0.6 * n2);

    // Redam di area yang ada teksnya supaya tetap terbaca
    float textMask = 1.0 - smoothstep(0.10, 0.45, luma(src.rgb));

    float amount = band * textMask * AURORA_STRENGTH;

    fragColor = vec4(src.rgb + aurora * amount,
                     clamp(src.a + amount * 0.5, 0.0, 1.0));
}
