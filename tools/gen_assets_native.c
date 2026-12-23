#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <zlib.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static uint32_t crc_table[256];
static int crc_init = 0;

static void init_crc(void) {
    if (crc_init) return;
    for (uint32_t n = 0; n < 256; n++) {
        uint32_t c = n;
        for (int k = 0; k < 8; k++) {
            c = (c & 1) ? (0xedb88320U ^ (c >> 1)) : (c >> 1);
        }
        crc_table[n] = c;
    }
    crc_init = 1;
}

static uint32_t update_crc(uint32_t crc, const uint8_t *buf, size_t len) {
    uint32_t c = crc;
    for (size_t i = 0; i < len; i++) {
        c = crc_table[(c ^ buf[i]) & 0xff] ^ (c >> 8);
    }
    return c;
}

static void write_be32(FILE *f, uint32_t v) {
    uint8_t b[4] = {(uint8_t)(v >> 24), (uint8_t)(v >> 16), (uint8_t)(v >> 8), (uint8_t)(v & 0xff)};
    fwrite(b, 1, 4, f);
}

static void write_chunk(FILE *f, const char *type, const uint8_t *data, size_t len) {
    init_crc();
    write_be32(f, (uint32_t)len);
    fwrite(type, 1, 4, f);
    if (len > 0) fwrite(data, 1, len, f);
    uint32_t crc = 0xffffffffU;
    crc = update_crc(crc, (const uint8_t *)type, 4);
    if (len > 0) crc = update_crc(crc, data, len);
    crc ^= 0xffffffffU;
    write_be32(f, crc);
}

static int save_png_rgb(const char *path, int w, int h, const uint8_t *rgb, int zlevel) {
    FILE *f = fopen(path, "wb");
    if (!f) {
        fprintf(stderr, "Failed to open %s\n", path);
        return -1;
    }
    static const uint8_t sig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
    fwrite(sig, 1, 8, f);

    uint8_t ihdr[13];
    ihdr[0] = (uint8_t)(w >> 24); ihdr[1] = (uint8_t)(w >> 16); ihdr[2] = (uint8_t)(w >> 8); ihdr[3] = (uint8_t)w;
    ihdr[4] = (uint8_t)(h >> 24); ihdr[5] = (uint8_t)(h >> 16); ihdr[6] = (uint8_t)(h >> 8); ihdr[7] = (uint8_t)h;
    ihdr[8] = 8; // bit depth
    ihdr[9] = 2; // RGB
    ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
    write_chunk(f, "IHDR", ihdr, 13);

    size_t row_bytes = (size_t)w * 3;
    size_t raw_size = (row_bytes + 1) * (size_t)h;
    uint8_t *raw = (uint8_t *)malloc(raw_size);
    if (!raw) { fclose(f); return -1; }
    for (int y = 0; y < h; y++) {
        uint8_t *dst = raw + (size_t)y * (row_bytes + 1);
        dst[0] = 0; // filter None
        memcpy(dst + 1, rgb + (size_t)y * row_bytes, row_bytes);
    }

    uLongf comp_bound = compressBound((uLong)raw_size);
    uint8_t *comp = (uint8_t *)malloc(comp_bound);
    if (!comp) { free(raw); fclose(f); return -1; }
    uLongf comp_len = comp_bound;
    int zret = compress2(comp, &comp_len, raw, (uLong)raw_size, zlevel);
    free(raw);
    if (zret != Z_OK) { free(comp); fclose(f); return -1; }

    write_chunk(f, "IDAT", comp, (size_t)comp_len);
    free(comp);
    write_chunk(f, "IEND", NULL, 0);
    fclose(f);
    return 0;
}

static inline uint32_t hash2d(int x, int y, uint32_t seed) {
    uint32_t h = (uint32_t)x * 374761393U + (uint32_t)y * 668265263U + seed * 1442695041U;
    h = (h ^ (h >> 13)) * 1274126177U;
    return h ^ (h >> 16);
}

static inline float fade(float t) { return t * t * (3.0f - 2.0f * t); }
static inline float lerpf(float a, float b, float t) { return a + (b - a) * t; }
static inline float clamp01(float v) { return v < 0.0f ? 0.0f : (v > 1.0f ? 1.0f : v); }

static float value_noise_tile(float x, float y, int period_x, int period_y, uint32_t seed) {
    int xi = (int)floorf(x);
    int yi = (int)floorf(y);
    float xf = fade(x - (float)xi);
    float yf = fade(y - (float)yi);
    int x0 = ((xi % period_x) + period_x) % period_x;
    int y0 = ((yi % period_y) + period_y) % period_y;
    int x1 = (x0 + 1) % period_x;
    int y1 = (y0 + 1) % period_y;
    float v00 = (float)(hash2d(x0, y0, seed) & 0xffff) / 65535.0f;
    float v10 = (float)(hash2d(x1, y0, seed) & 0xffff) / 65535.0f;
    float v01 = (float)(hash2d(x0, y1, seed) & 0xffff) / 65535.0f;
    float v11 = (float)(hash2d(x1, y1, seed) & 0xffff) / 65535.0f;
    return lerpf(lerpf(v00, v10, xf), lerpf(v01, v11, xf), yf);
}

static float fbm_tile(float u, float v, int base_px, int base_py, int octaves, uint32_t seed) {
    float sum = 0.0f, amp = 0.5f, norm = 0.0f;
    int px = base_px, py = base_py;
    for (int i = 0; i < octaves; i++) {
        sum += value_noise_tile(u * px, v * py, px, py, seed + (uint32_t)i * 131U) * amp;
        norm += amp;
        amp *= 0.5f;
        px *= 2; py *= 2;
    }
    return sum / norm;
}

static void generate_kz_map(const char *path, int w, int h, int mode, uint32_t seed, int zlevel) {
    // mode: 0=topographic relief, 1=satellite biome, 2=heightmap, 3=night_lights, 4=winter, 5=autumn
    uint8_t *rgb = (uint8_t *)malloc((size_t)w * (size_t)h * 3);
    if (!rgb) return;

    // Geographic landmarks in UV [0..1] across Kazakhstan bbox (lon 46.49..87.31, lat 55.44..40.56)
    const float cities[][3] = {
        {0.612f, 0.288f, 1.0f}, // Astana
        {0.745f, 0.820f, 1.15f}, // Almaty
        {0.566f, 0.880f, 0.90f}, // Shymkent
        {0.652f, 0.379f, 0.65f}, // Karaganda
        {0.262f, 0.347f, 0.62f}, // Aktobe
        {0.133f, 0.561f, 0.58f}, // Atyrau
        {0.115f, 0.792f, 0.55f}, // Aktau
        {0.885f, 0.369f, 0.52f}, // Oskemen
        {0.747f, 0.212f, 0.56f}, // Pavlodar
        {0.420f, 0.149f, 0.52f}, // Kostanay
        {0.533f, 0.816f, 0.48f}, // Turkistan
    };
    const int n_cities = 11;

    for (int y = 0; y < h; y++) {
        float v = (float)y / (float)(h - 1);
        for (int x = 0; x < w; x++) {
            float u = (float)x / (float)(w - 1);
            float n1 = fbm_tile(u, v, 8, 5, 5, seed);
            float n2 = fbm_tile(u, v, 24, 15, 3, seed + 777);
            float micro = (float)(hash2d(x, y, seed + 999) & 0xff) / 255.0f;

            // Elevation shaping: Tian Shan / Zailiyskiy Alatau SE, Altai E, Caspian depression W
            float elev = 0.28f + (n1 - 0.5f) * 0.28f + (n2 - 0.5f) * 0.10f;
            float dx_alatau = u - 0.84f, dy_alatau = v - 0.84f;
            elev += 0.68f * expf(-(dx_alatau * dx_alatau * 22.0f + dy_alatau * dy_alatau * 18.0f));
            float dx_altai = u - 0.94f, dy_altai = v - 0.38f;
            elev += 0.62f * expf(-(dx_altai * dx_altai * 28.0f + dy_altai * dy_altai * 16.0f));
            float dx_ulytau = u - 0.52f, dy_ulytau = v - 0.50f;
            elev += 0.22f * expf(-(dx_ulytau * dx_ulytau * 40.0f + dy_ulytau * dy_ulytau * 35.0f));
            // Caspian Sea W
            float caspian_d = (u - 0.03f) * (u - 0.03f) * 28.0f + (v - 0.72f) * (v - 0.72f) * 5.0f;
            int is_caspian = (caspian_d < 0.28f);
            // Lake Balkhash crescent
            float bx = (u - 0.70f), by = (v - 0.62f);
            int is_balkhash = ((bx * bx * 140.0f + (by - bx * 0.45f) * (by - bx * 0.45f) * 900.0f) < 0.48f);
            // Aral Sea remnant
            float ax = (u - 0.34f), ay = (v - 0.68f);
            int is_aral = ((ax * ax * 280.0f + ay * ay * 240.0f) < 0.24f);

            elev = clamp01(elev);
            float r = 0, g = 0, b = 0;

            if (mode == 2) {
                // High-precision topographic heightmap
                float hv = (is_caspian || is_balkhash || is_aral) ? 0.04f : elev;
                r = hv * 255.0f; g = hv * 255.0f; b = hv * 255.0f;
            } else if (mode == 3) {
                // Night lights across Kazakhstan
                float base = 8.0f + elev * 22.0f + micro * 10.0f;
                r = base * 0.7f; g = base * 0.9f; b = base * 1.4f;
                if (is_caspian || is_balkhash || is_aral) { r = 4; g = 10; b = 22; }
                float glow = 0.0f;
                for (int c = 0; c < n_cities; c++) {
                    float d2 = (u - cities[c][0]) * (u - cities[c][0]) + (v - cities[c][1]) * (v - cities[c][1]);
                    glow += cities[c][2] * expf(-d2 * 1400.0f);
                }
                // Faint highway glow lines
                float hw_line = expf(-fabsf((v - 0.29f) - (u - 0.61f) * 4.0f) * 42.0f) * 0.28f;
                float tot = clamp01(glow + hw_line * n2);
                r += tot * 255.0f; g += tot * 195.0f; b += tot * 90.0f;
            } else {
                if (is_caspian || is_balkhash || is_aral) {
                    float depth = clamp01(n2 * 0.4f + 0.35f);
                    r = lerpf(12.0f, 36.0f, depth);
                    g = lerpf(62.0f, 128.0f, depth);
                    b = lerpf(108.0f, 178.0f, depth);
                } else if (elev > 0.74f) {
                    float s = clamp01((elev - 0.74f) / 0.24f);
                    r = lerpf(160.0f, 244.0f, s); g = lerpf(162.0f, 248.0f, s); b = lerpf(168.0f, 255.0f, s);
                } else if (elev > 0.56f) {
                    float m = clamp01((elev - 0.56f) / 0.18f);
                    r = lerpf(132.0f, 162.0f, m); g = lerpf(108.0f, 128.0f, m); b = lerpf(78.0f, 96.0f, m);
                } else if (mode == 4) { // Winter snow steppe
                    r = lerpf(185.0f, 232.0f, n1); g = lerpf(196.0f, 238.0f, n1); b = lerpf(210.0f, 246.0f, n1);
                } else if (mode == 5) { // Autumn golden steppe
                    r = lerpf(154.0f, 212.0f, n1); g = lerpf(118.0f, 166.0f, n1); b = lerpf(52.0f, 84.0f, n1);
                } else if (mode == 1) { // Satellite biome
                    float desert = clamp01((v - 0.45f) * 1.6f) * (1.0f - elev * 0.4f);
                    r = lerpf(lerpf(86.0f, 134.0f, n1), 196.0f, desert * 0.65f);
                    g = lerpf(lerpf(118.0f, 146.0f, n1), 166.0f, desert * 0.55f);
                    b = lerpf(lerpf(62.0f, 82.0f, n1), 108.0f, desert * 0.45f);
                } else { // Topographic relief with contour lines
                    float contour = fabsf(fmodf(elev * 22.0f, 1.0f) - 0.5f) < 0.035f ? 0.80f : 1.0f;
                    r = lerpf(92.0f, 178.0f, elev) * contour;
                    g = lerpf(126.0f, 152.0f, elev) * contour;
                    b = lerpf(74.0f, 98.0f, elev) * contour;
                }
                // Crisp micro-grain & hillshade
                float grain = (micro - 0.5f) * 16.0f;
                r += grain; g += grain; b += grain;
            }
            size_t idx = ((size_t)y * (size_t)w + (size_t)x) * 3;
            rgb[idx]     = (uint8_t)(r < 0 ? 0 : (r > 255 ? 255 : r));
            rgb[idx + 1] = (uint8_t)(g < 0 ? 0 : (g > 255 ? 255 : g));
            rgb[idx + 2] = (uint8_t)(b < 0 ? 0 : (b > 255 ? 255 : b));
        }
    }
    save_png_rgb(path, w, h, rgb, zlevel);
    free(rgb);
}

static void generate_pbr_set(const char *dir, const char *name, int size, uint32_t seed, int kind, int zlevel) {
    // kind: 0=asphalt, 1=steppe, 2=granite, 3=sandstone, 4=glass, 5=marble_gold, 6=concrete, 7=snow_rock, 8=ballast, 9=sand_dunes
    uint8_t *alb = (uint8_t *)malloc((size_t)size * (size_t)size * 3);
    uint8_t *nrm = (uint8_t *)malloc((size_t)size * (size_t)size * 3);
    uint8_t *rgh = (uint8_t *)malloc((size_t)size * (size_t)size * 3);
    float *hgt = (float *)malloc((size_t)size * (size_t)size * sizeof(float));
    if (!alb || !nrm || !rgh || !hgt) { free(alb); free(nrm); free(rgh); free(hgt); return; }

    for (int y = 0; y < size; y++) {
        float v = (float)y / (float)size;
        for (int x = 0; x < size; x++) {
            float u = (float)x / (float)size;
            float n = fbm_tile(u, v, 8, 8, 5, seed);
            float f = fbm_tile(u, v, 32, 32, 3, seed + 55);
            float grain = (float)(hash2d(x, y, seed + 777) & 0xff) / 255.0f;
            float r = 128, g = 128, b = 128, h = n, rough = 0.65f;

            switch (kind) {
                case 0: { // Asphalt
                    float base = 36.0f + n * 24.0f + f * 18.0f + grain * 18.0f;
                    float lane = (fabsf(u - 0.5f) < 0.015f && fmodf(v * 8.0f, 1.0f) < 0.55f) ? 1.0f : 0.0f;
                    r = lerpf(base, 240.0f, lane); g = lerpf(base + 2.0f, 206.0f, lane); b = lerpf(base + 6.0f, 92.0f, lane);
                    h = n * 0.4f + grain * 0.6f; rough = 0.72f + (f - 0.5f) * 0.25f; break;
                }
                case 1: { // Steppe grass & soil
                    r = lerpf(98.0f, 162.0f, n) + grain * 18.0f;
                    g = lerpf(108.0f, 148.0f, n) + (f - 0.5f) * 26.0f;
                    b = lerpf(54.0f, 84.0f, n) + grain * 12.0f;
                    h = n * 0.6f + f * 0.4f; rough = 0.85f; break;
                }
                case 2: { // Granite plaza tiles
                    int gx = (int)(u * 8.0f), gy = (int)(v * 8.0f);
                    float fu = fmodf(u * 8.0f, 1.0f), fv = fmodf(v * 8.0f, 1.0f);
                    float mortar = (fu < 0.03f || fv < 0.03f) ? 0.0f : 1.0f;
                    float tv = (float)(hash2d(gx, gy, seed) & 0xff) / 255.0f;
                    float base = (158.0f + tv * 36.0f + grain * 16.0f) * (0.45f + 0.55f * mortar);
                    r = base + 8.0f; g = base + 4.0f; b = base;
                    h = mortar * (0.6f + n * 0.3f); rough = 0.35f + (1.0f - mortar) * 0.55f; break;
                }
                case 3: { // Charyn red sandstone strata
                    float band = 0.5f + 0.5f * sinf((v * 14.0f + n * 2.8f) * (float)M_PI);
                    r = lerpf(145.0f, 218.0f, band) + grain * 18.0f;
                    g = lerpf(64.0f, 122.0f, band) + grain * 14.0f;
                    b = lerpf(36.0f, 68.0f, band) + grain * 10.0f;
                    h = band * 0.7f + f * 0.3f; rough = 0.88f; break;
                }
                case 4: { // Skyscraper glass curtain wall
                    float fu = fmodf(u * 12.0f, 1.0f), fv = fmodf(v * 20.0f, 1.0f);
                    float mull = (fu < 0.06f || fv < 0.08f) ? 1.0f : 0.0f;
                    float lit = ((hash2d((int)(u * 12.0f), (int)(v * 20.0f), seed) % 10) > 6) ? 1.0f : 0.0f;
                    r = lerpf(lerpf(28.0f, 240.0f, lit * 0.7f), 55.0f, mull);
                    g = lerpf(lerpf(56.0f, 210.0f, lit * 0.7f), 62.0f, mull);
                    b = lerpf(lerpf(98.0f, 145.0f, lit * 0.6f), 74.0f, mull);
                    h = mull ? 0.85f : 0.25f + n * 0.08f; rough = mull ? 0.52f : 0.08f; break;
                }
                case 5: { // Baiterek marble & gold lattice
                    float lat = fabsf(sinf((u + v) * 24.0f * (float)M_PI)) * fabsf(sinf((u - v) * 24.0f * (float)M_PI));
                    float is_gold = lat < 0.14f ? 1.0f : 0.0f;
                    r = lerpf(224.0f + n * 24.0f, 248.0f, is_gold);
                    g = lerpf(226.0f + n * 22.0f, 204.0f, is_gold);
                    b = lerpf(232.0f + n * 18.0f, 52.0f, is_gold);
                    h = 0.5f + is_gold * 0.4f + f * 0.1f; rough = is_gold ? 0.15f : 0.28f; break;
                }
                case 6: { // Concrete facade panels
                    float fu = fmodf(u * 4.0f, 1.0f), fv = fmodf(v * 6.0f, 1.0f);
                    float seam = (fu < 0.02f || fv < 0.025f) ? 0.0f : 1.0f;
                    float c = (138.0f + n * 38.0f + grain * 18.0f) * (0.55f + 0.45f * seam);
                    r = c; g = c + 2.0f; b = c + 5.0f;
                    h = seam * (0.5f + f * 0.5f); rough = 0.78f; break;
                }
                case 7: { // Alatau snow rock
                    float snow = clamp01((n - 0.46f) * 4.5f);
                    r = lerpf(82.0f + f * 48.0f, 240.0f, snow) + grain * 12.0f;
                    g = lerpf(86.0f + f * 46.0f, 245.0f, snow) + grain * 12.0f;
                    b = lerpf(96.0f + f * 44.0f, 252.0f, snow) + grain * 12.0f;
                    h = n * 0.7f + f * 0.3f; rough = lerpf(0.82f, 0.42f, snow); break;
                }
                case 8: { // Railway ballast gravel
                    float g1 = 68.0f + grain * 78.0f + (f - 0.5f) * 32.0f;
                    r = g1 + 6.0f; g = g1; b = g1 - 5.0f;
                    h = grain * 0.6f + f * 0.4f; rough = 0.94f; break;
                }
                default: { // Desert sand dunes
                    float rip = 0.5f + 0.5f * sinf((u * 18.0f + n * 3.0f) * (float)M_PI);
                    r = lerpf(192.0f, 232.0f, rip) + grain * 12.0f;
                    g = lerpf(154.0f, 198.0f, rip) + grain * 10.0f;
                    b = lerpf(98.0f, 134.0f, rip) + grain * 8.0f;
                    h = rip * 0.75f + f * 0.25f; rough = 0.86f; break;
                }
            }
            size_t idx = ((size_t)y * (size_t)size + (size_t)x);
            hgt[idx] = h;
            alb[idx * 3]     = (uint8_t)(r < 0 ? 0 : (r > 255 ? 255 : r));
            alb[idx * 3 + 1] = (uint8_t)(g < 0 ? 0 : (g > 255 ? 255 : g));
            alb[idx * 3 + 2] = (uint8_t)(b < 0 ? 0 : (b > 255 ? 255 : b));
            uint8_t rv = (uint8_t)(clamp01(rough + (grain - 0.5f) * 0.14f) * 255.0f);
            rgh[idx * 3] = rv; rgh[idx * 3 + 1] = (uint8_t)(clamp01(h) * 255.0f); rgh[idx * 3 + 2] = (uint8_t)(clamp01(0.35f + n * 0.65f) * 255.0f);
        }
    }

    // Sobel-like tangent normal map
    for (int y = 0; y < size; y++) {
        int yp = (y + 1) % size, ym = (y + size - 1) % size;
        for (int x = 0; x < size; x++) {
            int xp = (x + 1) % size, xm = (x + size - 1) % size;
            float gx = (hgt[(size_t)y * size + xp] - hgt[(size_t)y * size + xm]) * 14.0f;
            float gy = (hgt[(size_t)yp * size + x] - hgt[(size_t)ym * size + x]) * 14.0f;
            float nx = -gx, ny = -gy, nz = 1.0f;
            float inv = 1.0f / sqrtf(nx * nx + ny * ny + nz * nz);
            size_t idx = ((size_t)y * size + x) * 3;
            nrm[idx]     = (uint8_t)((nx * inv * 0.5f + 0.5f) * 255.0f);
            nrm[idx + 1] = (uint8_t)((ny * inv * 0.5f + 0.5f) * 255.0f);
            nrm[idx + 2] = (uint8_t)((nz * inv * 0.5f + 0.5f) * 255.0f);
        }
    }

    char path[1024];
    snprintf(path, sizeof(path), "%s/%s_albedo.png", dir, name);
    save_png_rgb(path, size, size, alb, zlevel);
    snprintf(path, sizeof(path), "%s/%s_normal.png", dir, name);
    save_png_rgb(path, size, size, nrm, zlevel);
    snprintf(path, sizeof(path), "%s/%s_orm.png", dir, name);
    save_png_rgb(path, size, size, rgh, zlevel);

    free(alb); free(nrm); free(rgh); free(hgt);
}

static void generate_landscape_plate(const char *path, int w, int h, int theme, uint32_t seed, int zlevel) {
    // Rich Kazakhstan golden-hour/night landscape with mountains, sun/moon glow, city skyline or Baiterek silhouette
    uint8_t *rgb = (uint8_t *)malloc((size_t)w * (size_t)h * 3);
    if (!rgb) return;
    float r1 = 22, g1 = 44, b1 = 98, r2 = 246, g2 = 134, b2 = 52;
    if (theme == 1) { r1 = 10; g1 = 20; b1 = 52; r2 = 44; g2 = 118; b2 = 186; } // Night Astana
    else if (theme == 2) { r1 = 36; g1 = 14; b1 = 22; r2 = 226; g2 = 96; b2 = 46; } // Charyn Canyon
    else if (theme == 3) { r1 = 12; g1 = 48; b1 = 84; r2 = 82; g2 = 184; b2 = 216; } // Caspian Aktau
    else if (theme == 4) { r1 = 6; g1 = 12; b1 = 34; r2 = 198; g2 = 72; b2 = 142; } // VIP Almaty Night
    else if (theme == 5) { r1 = 14; g1 = 28; b1 = 62; r2 = 232; g2 = 166; b2 = 62; } // Steppe Gold

    float sun_u = 0.50f + (float)(theme % 3 - 1) * 0.14f;
    float sun_v = 0.48f;

    for (int y = 0; y < h; y++) {
        float v = (float)y / (float)(h - 1);
        for (int x = 0; x < w; x++) {
            float u = (float)x / (float)(w - 1);
            float n = fbm_tile(u, v, 6, 4, 4, seed);
            float grain = (float)(hash2d(x, y, seed + 33) & 0xff) / 255.0f;
            float t = clamp01(v * 1.45f);
            float r = lerpf(r1, r2, t) + (n - 0.5f) * 28.0f;
            float g = lerpf(g1, g2, t) + (n - 0.5f) * 24.0f;
            float b = lerpf(b1, b2, t) + (n - 0.5f) * 24.0f;

            float du = (u - sun_u) * ((float)w / (float)h);
            float dv = (v - sun_v);
            float d2 = du * du + dv * dv;
            float glow = expf(-d2 * 18.0f) * 0.95f;
            r += glow * 255.0f; g += glow * 212.0f; b += glow * 110.0f;

            float h_far = 0.58f - 0.15f * fbm_tile(u, 0.25f, 6, 2, 4, seed + 11);
            float h_near = 0.72f - 0.12f * fbm_tile(u, 0.75f, 10, 2, 4, seed + 22);
            if (v > h_far) { r = lerpf(r * 0.35f, 30.0f, 0.65f); g = lerpf(g * 0.35f, 36.0f, 0.65f); b = lerpf(b * 0.45f, 62.0f, 0.65f); }
            if (v > h_near) { r = 14.0f + n * 24.0f; g = 18.0f + n * 22.0f; b = 28.0f + n * 30.0f; }

            if (theme == 0) {
                float cx = fabsf(u - 0.5f);
                if (v > 0.36f && v < 0.78f && cx < lerpf(0.012f, 0.004f, clamp01((v - 0.40f) / 0.38f))) {
                    r = 236; g = 240; b = 248;
                }
                float orb_d = (u - 0.5f) * (u - 0.5f) * ((float)w / (float)h) * ((float)w / (float)h) + (v - 0.35f) * (v - 0.35f);
                if (orb_d < 0.0022f) {
                    r = 255.0f; g = 212.0f; b = 52.0f;
                }
            }

            if (v > 0.80f) {
                float road_hw = lerpf(0.015f, 0.24f, (v - 0.80f) / 0.20f);
                if (fabsf(u - 0.5f) < road_hw) {
                    r = 26.0f + grain * 18.0f; g = 28.0f + grain * 18.0f; b = 36.0f + grain * 20.0f;
                    if (fabsf(u - 0.5f) < 0.004f && fmodf(v * 35.0f, 1.0f) < 0.5f) { r = 250; g = 204; b = 46; }
                }
            }

            r += (grain - 0.5f) * 10.0f;
            g += (grain - 0.5f) * 10.0f;
            b += (grain - 0.5f) * 10.0f;
            size_t idx = ((size_t)y * (size_t)w + (size_t)x) * 3;
            rgb[idx]     = (uint8_t)(r < 0 ? 0 : (r > 255 ? 255 : r));
            rgb[idx + 1] = (uint8_t)(g < 0 ? 0 : (g > 255 ? 255 : g));
            rgb[idx + 2] = (uint8_t)(b < 0 ? 0 : (b > 255 ? 255 : b));
        }
    }
    save_png_rgb(path, w, h, rgb, zlevel);
    free(rgb);
}

static void write_wav_header(FILE *f, uint32_t sample_rate, uint16_t channels, uint32_t num_frames) {
    uint32_t data_bytes = num_frames * channels * 2;
    uint32_t riff_size = 36 + data_bytes;
    uint32_t byte_rate = sample_rate * channels * 2;
    uint16_t block_align = channels * 2;
    uint16_t bits = 16;
    uint16_t pcm = 1;
    fwrite("RIFF", 1, 4, f); fwrite(&riff_size, 4, 1, f); fwrite("WAVE", 1, 4, f);
    fwrite("fmt ", 1, 4, f); uint32_t fmt_sz = 16; fwrite(&fmt_sz, 4, 1, f);
    fwrite(&pcm, 2, 1, f); fwrite(&channels, 2, 1, f); fwrite(&sample_rate, 4, 1, f);
    fwrite(&byte_rate, 4, 1, f); fwrite(&block_align, 2, 1, f); fwrite(&bits, 2, 1, f);
    fwrite("data", 1, 4, f); fwrite(&data_bytes, 4, 1, f);
}

static void generate_audio_wav(const char *path, int seconds, int mode, uint32_t seed) {
    const uint32_t sr = 48000;
    uint32_t nf = (uint32_t)seconds * sr;
    FILE *f = fopen(path, "wb");
    if (!f) return;
    write_wav_header(f, sr, 2, nf);

    static const float scale[8] = {146.83f, 174.61f, 196.00f, 220.00f, 261.63f, 293.66f, 349.23f, 392.00f};
    uint32_t rng = seed ? seed : 1234567U;
    float lp_l = 0.0f, lp_r = 0.0f;
    float note_freq = scale[0], drone_ph = 0.0f, lead_ph = 0.0f, note_t = 0.0f;
    const uint32_t chunk = 4096;
    int16_t buf[chunk * 2];

    for (uint32_t i = 0; i < nf; i += chunk) {
        uint32_t n = (i + chunk <= nf) ? chunk : (nf - i);
        for (uint32_t j = 0; j < n; j++) {
            uint32_t idx = i + j;
            float t = (float)idx / (float)sr;
            rng = rng * 1664525U + 1013904223U;
            float wn = ((float)(rng >> 16) / 32768.0f) - 1.0f;
            float sl = 0.0f, sr_v = 0.0f;

            if (mode == 0) {
                float beat = 0.375f;
                if (note_t <= 0.0f) {
                    note_freq = scale[(rng >> 24) & 7];
                    note_t = beat * (((rng >> 20) & 3) == 0 ? 2.0f : 1.0f);
                }
                note_t -= 1.0f / (float)sr;
                float env = expf(-fmodf(t, beat) * 9.5f);
                lead_ph += note_freq * 2.0f * (float)M_PI / (float)sr;
                drone_ph += 146.83f * 2.0f * (float)M_PI / (float)sr;
                float pluck = (sinf(lead_ph) + 0.48f * sinf(lead_ph * 2.0f) + 0.22f * sinf(lead_ph * 3.0f)) * env * 0.28f;
                float drone = (sinf(drone_ph) + 0.32f * sinf(drone_ph * 1.498f)) * (0.08f + 0.04f * sinf(t * 2.0f));
                sl = pluck + drone + wn * 0.008f;
                sr_v = pluck * 0.85f + drone * 1.15f + wn * 0.008f;
            } else if (mode == 1) {
                lp_l += 0.018f * (wn - lp_l);
                lp_r += 0.014f * (wn - lp_r);
                float gust = 0.42f + 0.28f * sinf(t * 0.31f) + 0.16f * sinf(t * 0.77f);
                sl = lp_l * gust * 0.95f;
                sr_v = lp_r * (0.45f + 0.26f * cosf(t * 0.27f)) * 0.95f;
            } else if (mode == 2) {
                lp_l += 0.22f * (wn - lp_l);
                lp_r += 0.20f * (wn - lp_r);
                sl = (lp_l * 0.34f + wn * 0.10f) * (0.85f + 0.15f * sinf(t * 0.4f));
                sr_v = (lp_r * 0.34f + wn * 0.10f) * (0.85f + 0.15f * cosf(t * 0.35f));
            } else if (mode == 3) {
                float f1 = 73.42f, f2 = 110.0f;
                float pad = sinf(t * f1 * 2.0f * (float)M_PI) * 0.14f + sinf(t * f2 * 2.0f * (float)M_PI) * 0.11f;
                float arp = sinf(t * scale[((int)(t * 4.0f)) & 7] * 2.0f * (float)M_PI) * expf(-fmodf(t * 4.0f, 1.0f) * 6.0f) * 0.16f;
                sl = pad + arp * 0.85f + wn * 0.012f;
                sr_v = pad * 0.9f + arp * 1.1f + wn * 0.012f;
            } else if (mode == 4) {
                float rpm = 92.0f + 22.0f * sinf(t * 0.42f);
                drone_ph += rpm * 2.0f * (float)M_PI / (float)sr;
                lp_l += 0.04f * (wn - lp_l);
                float eng = sinf(drone_ph) * 0.16f + sinf(drone_ph * 2.0f) * 0.11f + sinf(drone_ph * 3.0f) * 0.05f;
                sl = eng + lp_l * 0.22f;
                sr_v = eng * 0.96f + lp_l * 0.25f;
            } else if (mode == 5) {
                float cyc = fmodf(t, 1.25f);
                float clack = (expf(-cyc * 45.0f) + expf(-fabsf(cyc - 0.18f) * 45.0f)) * wn * 0.38f;
                lp_l += 0.02f * (wn - lp_l);
                sl = clack + lp_l * 0.35f;
                sr_v = clack * 0.9f + lp_l * 0.38f;
            } else {
                float wave = 0.25f + 0.55f * powf(0.5f + 0.5f * sinf(t * 0.55f), 2.0f);
                lp_l += 0.032f * (wn - lp_l);
                lp_r += 0.028f * (wn - lp_r);
                sl = lp_l * wave * 1.15f;
                sr_v = lp_r * wave * 1.10f;
            }

            if (sl > 0.92f) sl = 0.92f;
            if (sl < -0.92f) sl = -0.92f;
            if (sr_v > 0.92f) sr_v = 0.92f;
            if (sr_v < -0.92f) sr_v = -0.92f;
            buf[j * 2]     = (int16_t)(sl * 32767.0f);
            buf[j * 2 + 1] = (int16_t)(sr_v * 32767.0f);
        }
        fwrite(buf, 2, (size_t)n * 2, f);
    }
    fclose(f);
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr, "Usage: %s <core_dir> <hd_dir>\n", argv[0]);
        return 1;
    }
    const char *core = argv[1];
    const char *hd = argv[2];
    char p[1024];

    printf("[1/5] Generating CORE in-repo assets -> %s\n", core);
    snprintf(p, sizeof(p), "%s/boot_splash.png", core);
    generate_landscape_plate(p, 1280, 720, 0, 1001, 4);
    snprintf(p, sizeof(p), "%s/kz_map_relief.png", core);
    generate_kz_map(p, 1024, 640, 0, 2002, 4);
    snprintf(p, sizeof(p), "%s/music_steppe_dombra.wav", core);
    generate_audio_wav(p, 20, 0, 3003);
    snprintf(p, sizeof(p), "%s/amb_steppe_wind.wav", core);
    generate_audio_wav(p, 16, 1, 3004);

    printf("[2/5] Generating HD Kazakhstan 4K Maps -> %s/maps\n", hd);
    char maps_dir[768]; snprintf(maps_dir, sizeof(maps_dir), "%s/maps", hd);
    const char *map_names[6] = {
        "kz_topographic_4k", "kz_satellite_biome_4k", "kz_heightmap_4k",
        "kz_night_lights_4k", "kz_winter_season_4k", "kz_autumn_season_4k"
    };
    for (int i = 0; i < 6; i++) {
        snprintf(p, sizeof(p), "%s/%s.png", maps_dir, map_names[i]);
        generate_kz_map(p, 3840, 2400, i, 4000 + (uint32_t)i * 101, 1);
    }
    const char *reg_names[6] = {
        "region_astana_akmola", "region_almaty_jetisu", "region_shymkent_turkistan",
        "region_west_caspian", "region_east_altai_abai", "region_central_ulytau"
    };
    for (int i = 0; i < 6; i++) {
        snprintf(p, sizeof(p), "%s/%s.png", maps_dir, reg_names[i]);
        generate_kz_map(p, 2560, 2560, i % 2, 4800 + (uint32_t)i * 137, 1);
    }

    printf("[3/5] Generating HD 2K Seamless PBR Texture Sets -> %s/textures\n", hd);
    char tex_dir[768]; snprintf(tex_dir, sizeof(tex_dir), "%s/textures", hd);
    const char *pbr_names[10] = {
        "asphalt_kz", "steppe_grass", "granite_plaza", "charyn_sandstone", "almaty_glass",
        "baiterek_marble_gold", "concrete_facade", "alatau_snow_rock", "rail_ballast", "desert_dunes"
    };
    for (int i = 0; i < 10; i++) {
        generate_pbr_set(tex_dir, pbr_names[i], 2048, 6000 + (uint32_t)i * 211, i, 1);
    }

    printf("[4/5] Generating HD Landscape Briefing Plates -> %s/artwork\n", hd);
    char art_dir[768]; snprintf(art_dir, sizeof(art_dir), "%s/artwork", hd);
    snprintf(p, sizeof(p), "%s/boot_splash_4k.png", art_dir);
    generate_landscape_plate(p, 3840, 2160, 0, 7000, 1);
    const char *plate_names[14] = {
        "plate_astana_night", "plate_charyn_canyon", "plate_caspian_aktau", "plate_almaty_vip",
        "plate_steppe_gold", "plate_medeu_dawn", "plate_baikonur_launch", "plate_burabay_pines",
        "plate_shymkent_dusk", "plate_arena_dala", "plate_turkistan_sunset", "plate_altai_peaks",
        "plate_balkhash_breeze", "plate_khorgos_night"
    };
    for (int i = 0; i < 14; i++) {
        snprintf(p, sizeof(p), "%s/%s.png", art_dir, plate_names[i]);
        generate_landscape_plate(p, 1920, 1080, (i + 1) % 6, 7100 + (uint32_t)i * 97, 1);
    }

    printf("[5/5] Generating HD 48 kHz Stereo Audio Pack -> %s/audio\n", hd);
    char aud_dir[768]; snprintf(aud_dir, sizeof(aud_dir), "%s/audio", hd);
    struct { const char *name; int sec; int mode; uint32_t seed; } audios[] = {
        {"music_steppe_dombra_hd", 120, 0, 8001},
        {"music_kui_journey_hd",   120, 0, 8002},
        {"music_astana_night_hd",  120, 3, 8003},
        {"music_silk_road_hd",     120, 0, 8010},
        {"music_arena_tension_hd",  90, 3, 8009},
        {"amb_steppe_wind_hd",      90, 1, 8004},
        {"amb_almaty_rain_hd",      90, 2, 8005},
        {"amb_caspian_waves_hd",    90, 6, 8006},
        {"amb_astana_city_hd",      90, 1, 8011},
        {"amb_mountain_pass_hd",    90, 2, 8012},
        {"sfx_engine_cruise_hd",    60, 4, 8007},
        {"sfx_railway_freight_hd",  60, 5, 8008},
    };
    for (int i = 0; i < 12; i++) {
        snprintf(p, sizeof(p), "%s/%s.wav", aud_dir, audios[i].name);
        generate_audio_wav(p, audios[i].sec, audios[i].mode, audios[i].seed);
    }
    printf("Done generating native assets!\n");
    return 0;
}
