// =====================================================================
//  cursor-smear.glsl — ekor kursor yang menyusul saat pindah posisi
//  Uniform khusus Ghostty: iCurrentCursor, iPreviousCursor,
//  iCurrentCursorColor, iTimeCursorChange
// =====================================================================

// Lama animasi ekor (detik). Kecilkan biar makin snappy.
#define DURATION 0.16
// Seberapa pekat warna ekornya (0..1)
#define TRAIL_OPACITY 0.75
// Ghostty mengirim posisi kursor dengan origin kiri-ATAS,
// sedangkan fragCoord origin kiri-BAWAH -> perlu dibalik.
// Kalau ekornya muncul kebalik secara vertikal, ubah jadi 0.
#define FLIP_Y 1

// Titik tengah kursor dalam koordinat fragCoord
vec2 cursorCenter(vec4 c) {
    vec2 p = vec2(c.x + c.z * 0.5, c.y + c.w * 0.5);
#if FLIP_Y
    p.y = iResolution.y - p.y;
#endif
    return p;
}

// Jarak ke segmen garis a->b
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float dd = dot(ba, ba);
    float h = (dd > 0.0001) ? clamp(dot(pa, ba) / dd, 0.0, 1.0) : 0.0;
    return length(pa - ba * h);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 src = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = src;

    // Progres animasi sejak kursor terakhir pindah
    float t = clamp((iTime - iTimeCursorChange) / DURATION, 0.0, 1.0);
    if (t >= 1.0) return;

    vec2 from = cursorCenter(iPreviousCursor);
    vec2 to   = cursorCenter(iCurrentCursor);

    // Kursor tidak benar-benar pindah -> tidak usah gambar ekor
    if (distance(from, to) < 1.0) return;

    // Ujung ekor mengejar posisi baru (ease-out)
    float ease = 1.0 - pow(1.0 - t, 3.0);
    vec2 tail = mix(from, to, ease);

    // Tebal ekor mengikuti ukuran sel kursor
    float radius = min(iCurrentCursor.z, iCurrentCursor.w) * 0.5;
    float d = sdSegment(fragCoord, tail, to) - radius;

    // Tepi dihaluskan 1.5 px, ekor memudar seiring waktu
    float shape = 1.0 - smoothstep(-0.5, 1.5, d);
    float a = shape * (1.0 - t) * TRAIL_OPACITY;

    vec3 trailColor = iCurrentCursorColor.rgb;
    fragColor = vec4(mix(src.rgb, trailColor, a), max(src.a, a));
}
