// m_frame.hpp - optional frame in the two empty side bars of the cluster map (libmapplayer-m.so only).
// Sixteen designs in four concepts, chosen with MAP_FRAME=<name>: racing (m, msport, toro, id7, id7live, id7cockpit), luxury (id8, gold, pearl, id8cockpit),
// light (neon, aurora, ambient), nature (ocean, sakura, star). Pure decoration, except id7live: its left blade follows the
// road speed and its right blade the engine speed (live.hpp), without figures; without fresh values both stay dark. id7cockpit and id8cockpit are drawn by cockpit.hpp.
// Drawn only in the PaddingX columns left and right of the picture: the map itself is never touched, and the HUD
// picture, which is sampled from the map area alone, never shows them. Integers only (no float library on the unit).
#pragma once
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

namespace m_frame {
enum { Pad = 49, Rows = 313 };
enum Style { M = 0, MSport, Toro, Id8, Gold, Pearl, Neon, Aurora, Ambient, Ocean, Sakura, Star, Id7, Id7Live, Id7Cockpit, Id8Cockpit, Styles };

inline Style style_from(const char* name) {  // anything unknown: M
    static const char* const names[Styles] = {"m", "msport", "toro", "id8", "gold", "pearl", "neon", "aurora", "ambient", "ocean", "sakura", "star", "id7", "id7live", "id7cockpit", "id8cockpit"};
    for (int i = 0; name && i < Styles; ++i) if (!strcmp(name, names[i])) return Style(i);
    return M;
}

// A curve through its nodes, top to bottom: smooth in position, width and colour.
struct Node { short y, x, half; unsigned rgb; };  // y in rows; x and half width in 1/16 pixel from the outer edge
struct Line { const Node* node; short nodes, glow, shine; };  // glow: reach of the light in pixels; shine: white in the core, 0..256

inline uint8_t byte(int v) {
#ifdef NBT_FRAME_TEST
    if (v < 0 || v > 255) __builtin_trap();  // host tests: a colour outside its range would show as a stray pixel
#endif
    return uint8_t(v);
}

inline int ease(int a, int b, int t) { return a + (b - a) * (t * t / 1024 * (3 * 1024 - 2 * t) / 1024) / 1024; }  // t 0..1024
inline int slope(const Node* n, int i, int count) {  // of x at node i, in 1/64 per row
    const int a = i ? i - 1 : 0, b = i + 1 < count ? i + 1 : i;
    return (n[b].x - n[a].x) * 64 / (n[b].y - n[a].y);
}

// one row of one curve, added to what the bar holds already; mirrored counts from the bar's right end
inline void line_row(uint8_t* bar, bool mirrored, int y, const Line& line) {
    const Node* const n = line.node;
    if (y < n[0].y || y > n[line.nodes - 1].y) return;
    int i = 0;
    while (i + 2 < line.nodes && y > n[i + 1].y) ++i;
    const Node &a = n[i], &b = n[i + 1];
    const int span = b.y - a.y, t = (y - a.y) * 1024 / span, t2 = t * t / 1024, t3 = t2 * t / 1024;
    const int x = (a.x * (2 * t3 - 3 * t2 + 1024) + b.x * (3 * t2 - 2 * t3)
                   + slope(n, i, line.nodes) * span / 64 * (t3 - 2 * t2 + t) + slope(n, i + 1, line.nodes) * span / 64 * (t3 - t2)) / 1024;
    const int half = ease(a.half, b.half, t), reach = line.glow * 16;
    int color[3];  // B, G, R
    for (int c = 0; c < 3; ++c) color[c] = ease(a.rgb >> (8 * c) & 255, b.rgb >> (8 * c) & 255, t);
    for (int p = 0; p < Pad; ++p) {
        const int left = p * 16 > x - half ? p * 16 : x - half, right = p * 16 + 16 < x + half ? p * 16 + 16 : x + half;
        const int solid = right > left ? (right - left) * 16 : 0;  // 0..256
        const int middle = p * 16 + 8 > x ? p * 16 + 8 - x : x - p * 16 - 8, away = middle > half ? middle - half : 0;
        int cover = solid, white = 0;
        if (away < reach) {
            const int near = (reach - away) * 256 / reach, soft = near * near / 256 * near / 256 * 7 / 16;  // up to 112
            if (soft > cover) cover = soft;
        }
        if (!cover) continue;
        if (solid && middle < half) white = line.shine * (half - middle) / half * solid / 256;
        uint8_t* const pixel = bar + (mirrored ? Pad - 1 - p : p) * 4;
        for (int c = 0; c < 3; ++c) {
            const int lit = (color[c] + (255 - color[c]) * white / 256 * color[c] / 255) * cover / 256;
            pixel[c] = byte(pixel[c] + lit - pixel[c] * lit / 255);  // light over light, never past 255
        }
    }
}

// A round spot: pearl, petal or star. tall: height against width in 1/16; lean: sideways shift per row in 1/16.
struct Dot { short y, x, r, tall, lean, glow; unsigned rgb; };  // x, r in 1/16 pixel, y in rows, glow in pixels

inline int root(int v) { int r = 0; for (int b = 1 << 14; b; b >>= 1) if ((r + b) * (r + b) <= v) r += b; return r; }

inline void dot_row(uint8_t* bar, bool mirrored, int y, const Dot& d) {
    const int down = (y - d.y) * 16 * 16 / d.tall, reach = d.glow * 16;
    if (down > d.r + reach || -down > d.r + reach) return;
    for (int p = 0; p < Pad; ++p) {
        const int across = p * 16 + 8 - d.x - (y - d.y) * d.lean, away = root(across * across + down * down) - d.r;
        if (away >= reach) continue;
        const int solid = away <= -8 ? 256 : away < 8 ? (8 - away) * 16 : 0;  // hides what is behind the spot
        int cover = solid;
        const int near = (reach - (away > 0 ? away : 0)) * 256 / reach, soft = near * near / 256 * near / 256 * 7 / 16;
        if (soft > cover) cover = soft;
        // lit from the upper left: bright there, darker towards the rim
        const int ha = across + d.r / 3, hd = down + d.r / 3, lit = 270 - root(ha * ha + hd * hd) * 176 / (d.r + 8);
        const int light = lit < 120 ? 170 : lit < 200 ? 200 - (200 - lit) * 3 / 8 : lit < 256 ? lit : 256;
        uint8_t* const pixel = bar + (mirrored ? Pad - 1 - p : p) * 4;
        for (int c = 0; c < 3; ++c) {
            const int base = int(d.rgb >> (8 * c) & 255), high = light > 190 ? (light - 190) * 3 : 0;
            const int tone = (base * light / 256 + (255 - base * light / 256) * high / 256) * cover / 256;
            const int behind = pixel[c] * (256 - solid) / 256;
            pixel[c] = byte(behind + tone - behind * tone / 255);
        }
    }
}

struct Design { const Line* left; const Line* right; int lines; bool mirror; const Dot* dots; int count; };

#define NBT_LINE(nodes, glow, shine) {nodes, short(sizeof(nodes) / sizeof(nodes[0])), glow, shine}
#define NBT_DESIGN(l, r, mirror) {l, r, int(sizeof(l) / sizeof(l[0])), mirror, 0, 0}
#define NBT_DOTTED(l, d, mirror) {l, l, int(sizeof(l) / sizeof(l[0])), mirror, d, int(sizeof(d) / sizeof(d[0]))}
inline const Design& design(Style style) {
    // --- racing
    // M: the three colours as flowing ribbons
    static const Node m1[] = {{0, 330, 4, 0x123048}, {80, 190, 50, 0x6fb8f0}, {165, 250, 66, 0x9bd6ff}, {245, 170, 46, 0x5aa6e4}, {312, 250, 4, 0x123048}};
    static const Node m2[] = {{0, 440, 4, 0x061a38}, {80, 330, 46, 0x1c62c0}, {165, 412, 62, 0x2f7ee6}, {245, 320, 44, 0x1a58b0}, {312, 380, 4, 0x061a38}};
    static const Node m3[] = {{0, 550, 4, 0x3a060c}, {80, 470, 44, 0xd8202e}, {165, 572, 60, 0xff3c48}, {245, 468, 42, 0xc81c2a}, {312, 510, 4, 0x3a060c}};
    static const Line m[] = {NBT_LINE(m1, 7, 90), NBT_LINE(m2, 7, 70), NBT_LINE(m3, 7, 70)};
    // M Sport: one sweeping bow, blue on the left and red on the right
    static const Node s1[] = {{0, 700, 2, 0x041430}, {80, 380, 34, 0x1a66d8}, {160, 230, 74, 0x4cb0ff}, {240, 380, 34, 0x1a66d8}, {312, 700, 2, 0x041430}};
    static const Node s2[] = {{36, 700, 1, 0x04102a}, {100, 520, 14, 0x1650a8}, {160, 440, 24, 0x2a80dc}, {220, 520, 14, 0x1650a8}, {284, 700, 1, 0x04102a}};
    static const Node r1[] = {{0, 700, 2, 0x300408}, {80, 380, 34, 0xc81626}, {160, 230, 74, 0xff4a50}, {240, 380, 34, 0xc81626}, {312, 700, 2, 0x300408}};
    static const Node r2[] = {{36, 700, 1, 0x2a0408}, {100, 520, 14, 0x981020}, {160, 440, 24, 0xd42a38}, {220, 520, 14, 0x981020}, {284, 700, 1, 0x2a0408}};
    static const Line blue[] = {NBT_LINE(s1, 14, 200), NBT_LINE(s2, 6, 60)}, red[] = {NBT_LINE(r1, 14, 200), NBT_LINE(r2, 6, 60)};
    // Toro: flames rising from below
    static const Node t1[] = {{20, 330, 1, 0x400800}, {90, 210, 26, 0xf05a08}, {170, 330, 62, 0xff8a14}, {250, 230, 88, 0xffa628}, {312, 270, 40, 0x8a2404}};
    static const Node t2[] = {{84, 560, 1, 0x380600}, {150, 470, 24, 0xd83a08}, {216, 560, 54, 0xf4600c}, {276, 480, 66, 0xff8418}, {312, 500, 34, 0x701a04}};
    static const Node t3[] = {{150, 700, 1, 0x300400}, {212, 660, 16, 0xb01c08}, {264, 690, 30, 0xd83408}, {312, 660, 20, 0x501004}};
    static const Line toro[] = {NBT_LINE(t1, 12, 170), NBT_LINE(t2, 11, 130), NBT_LINE(t3, 9, 60)};
    // ID7: a slim silver blade with pointed ends, a red edge behind it and a fine line before it. Even from top to
    // bottom and without marks, so that it cannot be taken for a gauge.
    static const Node e1[] = {{0, 40, 1, 0x1a1e24}, {78, 460, 30, 0x8c96a2}, {156, 600, 60, 0xe4eaf1}, {234, 460, 30, 0x8c96a2}, {312, 40, 1, 0x1a1e24}};
    static const Node e2[] = {{8, 20, 1, 0x280406}, {78, 336, 13, 0xc41c18}, {156, 456, 26, 0xff382c}, {234, 336, 13, 0xc41c18}, {304, 20, 1, 0x280406}};
    static const Node e3[] = {{10, 210, 1, 0x0c1218}, {78, 578, 6, 0x6f92b4}, {156, 712, 9, 0xb8d6f2}, {234, 578, 6, 0x6f92b4}, {302, 210, 1, 0x0c1218}};
    static const Line blade[] = {NBT_LINE(e2, 9, 90), NBT_LINE(e1, 3, 150), NBT_LINE(e3, 3, 60)};
    // --- luxury
    // ID8: polished copper bow
    static const Node c1[] = {{0, 690, 2, 0x20140e}, {78, 390, 44, 0xa8714e}, {156, 250, 92, 0xe0a478}, {234, 390, 44, 0xa8714e}, {312, 690, 2, 0x20140e}};
    static const Node c2[] = {{40, 720, 1, 0x18100c}, {100, 580, 12, 0x6e4a36}, {156, 510, 20, 0x9a6a4c}, {212, 580, 12, 0x6e4a36}, {272, 720, 1, 0x18100c}};
    static const Line copper[] = {NBT_LINE(c1, 7, 170), NBT_LINE(c2, 4, 60)};
    // Gold: two fine threads twined around each other
    static const Node g1[] = {{0, 400, 1, 0x2c2110}, {52, 220, 14, 0xc89c50}, {104, 400, 22, 0xf0cc80}, {156, 580, 16, 0xc89c50}, {208, 400, 22, 0xf0cc80}, {260, 220, 14, 0xc89c50}, {312, 400, 1, 0x2c2110}};
    static const Node g2[] = {{0, 400, 1, 0x2c2110}, {52, 580, 12, 0x9a7434}, {104, 400, 18, 0xd8b060}, {156, 220, 14, 0xb08640}, {208, 400, 18, 0xd8b060}, {260, 580, 12, 0x9a7434}, {312, 400, 1, 0x2c2110}};
    static const Line gold[] = {NBT_LINE(g1, 8, 220), NBT_LINE(g2, 6, 140)};
    // Pearl: a string of round pearls, big in the middle
    static const Node p0[] = {{2, 392, 1, 0x1a1c22}, {156, 392, 6, 0x9aa2ae}, {310, 392, 1, 0x1a1c22}};
    static const Line string[] = {NBT_LINE(p0, 4, 0)};
    static const Dot pearls[] = {{156, 392, 256, 16, 0, 5, 0xece6ee}, {118, 392, 200, 16, 0, 4, 0xe2e0ea}, {194, 392, 200, 16, 0, 4, 0xe2e0ea},
                                 {88, 392, 150, 16, 0, 4, 0xd4d6e2}, {224, 392, 150, 16, 0, 4, 0xd4d6e2}, {64, 392, 112, 16, 0, 3, 0xc2c6d6},
                                 {248, 392, 112, 16, 0, 3, 0xc2c6d6}, {45, 392, 80, 16, 0, 3, 0xaab0c4}, {267, 392, 80, 16, 0, 3, 0xaab0c4},
                                 {30, 392, 54, 16, 0, 2, 0x8c94ac}, {282, 392, 54, 16, 0, 2, 0x8c94ac}};
    // --- light
    // Neon: a glowing tube, pink to violet to cyan
    static const Node n1[] = {{0, 640, 2, 0x30041c}, {60, 400, 24, 0xff3aa8}, {156, 230, 30, 0xb050ff}, {252, 400, 24, 0x28c8ff}, {312, 640, 2, 0x04242c}};
    static const Node n2[] = {{40, 700, 1, 0x20041a}, {100, 540, 11, 0xa02878}, {156, 480, 14, 0x6a34a8}, {212, 540, 11, 0x1c7a9c}, {272, 700, 1, 0x041a20}};
    static const Line neon[] = {NBT_LINE(n1, 17, 256), NBT_LINE(n2, 9, 120)};
    // Aurora: soft curtains, green to violet
    static const Node a1[] = {{0, 280, 1, 0x021814}, {70, 180, 60, 0x14b888}, {140, 290, 96, 0x30e0a4}, {215, 190, 70, 0x20a8cc}, {312, 270, 1, 0x0a0c30}};
    static const Node a2[] = {{0, 500, 1, 0x021420}, {84, 420, 46, 0x1890b0}, {160, 500, 76, 0x3c70e0}, {236, 390, 58, 0x7848d8}, {312, 470, 1, 0x140828}};
    static const Node a3[] = {{16, 680, 1, 0x0a0a28}, {110, 630, 30, 0x5040b8}, {190, 680, 44, 0x8c44c8}, {300, 620, 1, 0x180820}};
    static const Line aurora[] = {NBT_LINE(a1, 16, 40), NBT_LINE(a2, 15, 30), NBT_LINE(a3, 12, 20)};
    // Ambient: like the light strip of a door panel, no hard edge anywhere
    static const Node b1[] = {{0, 20, 2, 0x080418}, {90, 40, 20, 0x5a3cf0}, {170, 40, 26, 0x9a48f0}, {240, 40, 20, 0xe848b0}, {312, 20, 2, 0x180410}};
    static const Node b2[] = {{0, 20, 1, 0x040210}, {90, 60, 4, 0x3c28b0}, {170, 80, 4, 0x6a30b8}, {240, 60, 4, 0xa03080}, {312, 20, 1, 0x100208}};
    static const Line ambient[] = {NBT_LINE(b1, 24, 200), NBT_LINE(b2, 44, 0)};
    // --- nature
    // Ocean: waves crossing
    static const Node o1[] = {{0, 260, 1, 0x021820}, {40, 200, 20, 0x1890b8}, {95, 420, 44, 0x38c8e0}, {150, 210, 50, 0x48dce8}, {205, 420, 44, 0x30b8e0}, {262, 210, 24, 0x1880b8}, {312, 330, 1, 0x021420}};
    static const Node o2[] = {{0, 540, 1, 0x021028}, {46, 590, 16, 0x1458a8}, {102, 400, 34, 0x2080d0}, {156, 600, 38, 0x2c90e0}, {212, 400, 34, 0x1c70c8}, {266, 590, 18, 0x1450a0}, {312, 480, 1, 0x020c20}};
    static const Line ocean[] = {NBT_LINE(o1, 10, 150), NBT_LINE(o2, 9, 80)};
    // Sakura: petals drifting down beside a faint breeze
    static const Node k0[] = {{0, 520, 1, 0x20080f}, {80, 300, 5, 0x7a3c50}, {160, 470, 6, 0x8c485e}, {240, 270, 5, 0x7a3c50}, {312, 420, 1, 0x20080f}};
    static const Line breeze[] = {NBT_LINE(k0, 6, 0)};
    static const Dot petals[] = {{34, 470, 88, 40, -9, 5, 0xffb0c8}, {74, 250, 62, 36, 10, 5, 0xff9cba}, {104, 560, 58, 30, 12, 4, 0xffc0d4},
                                 {146, 330, 100, 38, -11, 6, 0xffb8cd}, {186, 590, 66, 40, -8, 4, 0xff9cb8}, {214, 270, 78, 32, 11, 5, 0xffacc6},
                                 {252, 500, 92, 38, -10, 5, 0xffb4ca}, {288, 230, 60, 34, 9, 4, 0xffa2be}};
    // Star: a milky way with stars of different size
    static const Node w1[] = {{0, 620, 1, 0x060818}, {90, 420, 20, 0x161e50}, {180, 380, 26, 0x2a2868}, {250, 260, 18, 0x1c184a}, {312, 160, 1, 0x080618}};
    static const Line milky[] = {NBT_LINE(w1, 22, 0)};
    static const Dot stars[] = {{24, 560, 32, 16, 0, 13, 0xe8eeff}, {42, 330, 16, 16, 0, 7, 0xb8c8ff}, {58, 620, 14, 16, 0, 7, 0xc8c0ff}, {72, 480, 22, 16, 0, 10, 0xdce6ff},
                                {90, 190, 19, 16, 0, 9, 0xffe6c8}, {106, 400, 14, 16, 0, 7, 0xc0d0ff}, {126, 580, 24, 16, 0, 10, 0xe0dcff}, {143, 330, 48, 16, 0, 19, 0xf4f6ff},
                                {160, 500, 14, 16, 0, 7, 0xb8c8ff}, {176, 170, 16, 16, 0, 7, 0xc8d4ff}, {190, 400, 20, 16, 0, 9, 0xffe8d0}, {208, 600, 28, 16, 0, 13, 0xdce6ff},
                                {224, 270, 16, 16, 0, 7, 0xd0c8ff}, {240, 440, 17, 16, 0, 9, 0xc0d0ff}, {256, 150, 25, 16, 0, 12, 0xe4ecff}, {276, 330, 35, 16, 0, 15, 0xf0f0ff},
                                {292, 540, 17, 16, 0, 9, 0xc8d4ff}};
    static const Design all[Styles] = {
        NBT_DESIGN(m, m, false), NBT_DESIGN(blue, red, true), NBT_DESIGN(toro, toro, true),
        NBT_DESIGN(copper, copper, true), NBT_DESIGN(gold, gold, true), NBT_DOTTED(string, pearls, true),
        NBT_DESIGN(neon, neon, true), NBT_DESIGN(aurora, aurora, true), NBT_DESIGN(ambient, ambient, true),
        NBT_DESIGN(ocean, ocean, true), NBT_DOTTED(breeze, petals, true), NBT_DOTTED(milky, stars, true),
        NBT_DESIGN(blade, blade, true), NBT_DESIGN(blade, blade, true), NBT_DESIGN(blade, blade, true), NBT_DESIGN(copper, copper, true)};
    return all[style];
}
#undef NBT_DESIGN
#undef NBT_DOTTED
#undef NBT_LINE

inline bool is_live() { return style_from(getenv("MAP_FRAME")) == Id7Live; }
inline int cockpit_kind() { const Style s = style_from(getenv("MAP_FRAME")); return s == Id7Cockpit ? 0 : s == Id8Cockpit ? 1 : -1; }  // cockpit::Kind; -1: none

// Both bars of a design into pixels that are zero.
inline void render(uint8_t* pixels, const Design& d) {
        for (int y = 0; y < Rows; ++y) {
            uint8_t* const left = pixels + y * 2 * Pad * 4;
            uint8_t* const right = left + Pad * 4;
            for (int i = 0; i < d.lines; ++i) {
                line_row(left, false, y, d.left[i]);
                line_row(right, d.mirror, y, d.right[i]);
            }
            for (int i = 0; i < d.count; ++i)
                for (int side = 0; side < 2; ++side) dot_row(side ? right : left, side && d.mirror, y, d.dots[i]);
        }
        for (int i = 3; i < Rows * 2 * Pad * 4; i += 4) pixels[i] = 255;
}
inline void darken(uint8_t* pixels) { for (int i = 0; i < Rows * 2 * Pad * 4; ++i) if (i % 4 != 3) pixels[i] = uint8_t(pixels[i] * 72 / 256); }

// The bars of the chosen design, drawn once; each picture only copies them. id7live starts dark, paint_live() lights it.
inline const uint8_t* bars() {
    static uint8_t pixels[Rows * 2 * Pad * 4];  // zero at start; only the capture thread comes here
    static bool drawn = false;
    if (!drawn && getenv("MAP_FRAME") && !strcmp(getenv("MAP_FRAME"), "off")) {  // only the HUD instruments are wanted: black as in the original
        for (int i = 3; i < Rows * 2 * Pad * 4; i += 4) pixels[i] = 255;
        drawn = true;
    }
    if (!drawn) {
        render(pixels, design(style_from(getenv("MAP_FRAME"))));
        if (is_live() || cockpit_kind() >= 0) darken(pixels);
        drawn = true;
    }
    return pixels;
}

// one packed BGRA row; pad = columns on each side, y of height. Any other size of picture: no frame.
inline void draw_row(uint8_t* row, unsigned width, unsigned pad, unsigned y, unsigned height) {
    if (pad != Pad || height != Rows || width < 2 * Pad || y >= height) return;
    const uint8_t* const both = bars() + y * 2 * Pad * 4;
    memcpy(row, both, Pad * 4);
    memcpy(row + (width - Pad) * 4, both + Pad * 4, Pad * 4);
}

// id7live: lights each blade from the bottom up to its level (0..256; -1: dark) in a finished picture. One thread only.
inline void paint_live(uint8_t* picture, unsigned width, unsigned height, int left, int right) {
    static uint8_t lit[Rows * 2 * Pad * 4], dark[sizeof(lit)];
    static bool drawn = false;
    if (height != Rows || width < 2 * Pad) return;
    if (!drawn) {
        render(lit, design(Id7Live));
        memcpy(dark, lit, sizeof(lit)); darken(dark);
        drawn = true;
    }
    for (int side = 0; side < 2; ++side) {
        const int level = side ? right : left, edge = Rows - 1 - level * (Rows - 1) / 256;  // the lit part starts at this row
        for (int y = 0; y < Rows; ++y) {
            const bool on = level > 0 && y >= edge;
            uint8_t* const to = picture + (y * int(width) + (side ? int(width) - Pad : 0)) * 4;
            memcpy(to, (on ? lit : dark) + (y * 2 + side) * Pad * 4, Pad * 4);
            if (on && y < edge + 3)  // a bright tip, so that the level is seen at a glance
                for (int i = 0; i < Pad * 4; ++i) if (i % 4 != 3) to[i] = byte(to[i] + (255 - to[i]) * to[i] / 255);
        }
    }
}
}  // namespace m_frame
