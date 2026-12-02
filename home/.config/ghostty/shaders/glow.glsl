// =====================================================================
//  glow.glsl — bloom lembut di sekitar teks + denyut halus
//  Aman untuk background transparan: alpha ikut naik hanya di area glow,
//  jadi blur KWin di belakang tetap kelihatan.
// =====================================================================

#define BLOOM_STRENGTH 0.30   // kuat cahaya (0 = mati)
#define BLOOM_RADIUS   2.2    // sebaran cahaya dalam piksel
#define BLOOM_THRESHOLD 0.35  // hanya piksel lebih terang dari ini yang bersinar
#define PULSE_SPEED    0.7    // kecepatan denyut
#define PULSE_AMOUNT   0.10   // kedalaman denyut (0 = tanpa denyut)

const float TAU = 6.2831853;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 src = texture(iChannel0, uv);

    vec2 px = BLOOM_RADIUS / iResolution.xy;

    // Dua cincin sampling (12 arah) — murah tapi cukup halus
    vec3 sum = vec3(0.0);
    float wsum = 0.0;
    for (int i = 0; i < 12; i++) {
        float ang = float(i) * (TAU / 12.0);
        vec2 dir = vec2(cos(ang), sin(ang));
        for (int r = 1; r <= 2; r++) {
            float fr = float(r);
            vec4 s = texture(iChannel0, uv + dir * px * fr);
            float w = 1.0 / fr;
            // dikali alpha supaya area kosong/transparan tidak ikut menyumbang
            sum += s.rgb * s.a * w;
            wsum += w;
        }
    }
    vec3 bloom = sum / wsum;

    // Sisakan bagian terangnya saja
    bloom = max(bloom - BLOOM_THRESHOLD, 0.0);

    float pulse = 1.0 + PULSE_AMOUNT * sin(iTime * PULSE_SPEED);
    vec3 add = bloom * BLOOM_STRENGTH * pulse;

    // Naikkan alpha secukupnya agar glow tetap terlihat di area transparan
    float a = clamp(src.a + luma(add) * 0.8, 0.0, 1.0);

    fragColor = vec4(src.rgb + add, a);
}
