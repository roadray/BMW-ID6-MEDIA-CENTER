// cockpit.hpp - MAP_FRAME=id7cockpit or id8cockpit (libmapplayer-m.so only): a speedometer and rev counter inside the cluster's
// map slot, left and right of the map. They cover the outer part of the map; its middle stays free. The cluster's own
// dials are drawn by the cluster and stay as they are. Values come from live.hpp; without fresh ones: "--" and dark blades.
// Never on the HUD: its picture is sampled from the same pixels, so the covered map is put back for it. Integers only.
#pragma once
#include <stdint.h>
#include <string.h>
#include "m_frame.hpp"

namespace cockpit {
enum { Width = 620, Rows = 313, Side = 168, Top = 22, Bottom = 290, TileW = 100, TileH = 44, TileY = 134, NumberX = 46, NumberY = 156,
       NumberUnit = 88, NumberHalf = 42 };
enum Kind { Id7 = 0, Id8, Kinds };  // slim silver blades, or the angular copper bands
inline int number_x(int kind) { return kind == Id8 ? 107 : int(NumberX); }  // from the outer edge: ID8 has its figures inside the angle
inline int number_half(int kind) { return kind == Id8 ? 27 : int(NumberHalf); }
inline int lean(int kind) { return kind == Id8 ? 0 : 7; }

// Characters as strokes on a grid 4 wide and 6 high; -1 lifts the pen, -2 ends.
inline const signed char* strokes(char c) {
    static const signed char d0[] = {1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0, -2}, d1[] = {1,1, 2,0, 2,6, -2},
        d2[] = {0,1, 1,0, 3,0, 4,1, 4,2, 0,6, 4,6, -2}, d3[] = {0,0, 4,0, 2,2, 3,2, 4,3, 4,5, 3,6, 1,6, 0,5, -2},
        d4[] = {3,6, 3,0, 0,4, 4,4, -2}, d5[] = {4,0, 0,0, 0,2, 3,2, 4,3, 4,5, 3,6, 0,6, -2},
        d6[] = {3,0, 1,0, 0,1, 0,5, 1,6, 3,6, 4,5, 4,4, 3,3, 0,3, -2}, d7[] = {0,0, 4,0, 1,6, -2},
        d8[] = {1,3, 0,2, 0,1, 1,0, 3,0, 4,1, 4,2, 3,3, 1,3, 0,4, 0,5, 1,6, 3,6, 4,5, 4,4, 3,3, -2},
        d9[] = {1,6, 3,6, 4,5, 4,1, 3,0, 1,0, 0,1, 0,2, 1,3, 4,3, -2},
        dot[] = {0,6, 0,6, -2}, dash[] = {0,3, 4,3, -2}, slash[] = {0,6, 4,0, -2}, none[] = {-2},
        k[] = {0,0, 0,6, -1, 4,2, 0,5, -1, 1,4, 4,6, -2}, m[] = {0,6, 0,2, 1,2, 2,3, 2,6, -1, 2,3, 3,2, 4,3, 4,6, -2},
        h[] = {0,0, 0,6, -1, 0,3, 1,2, 3,2, 4,3, 4,6, -2}, x[] = {0,2, 4,6, -1, 4,2, 0,6, -2},
        r[] = {0,2, 0,6, -1, 0,3, 1,2, 3,2, -2}, p[] = {0,8, 0,2, 3,2, 4,3, 4,5, 3,6, 0,6, -2};
    static const signed char* const digits[] = {d0, d1, d2, d3, d4, d5, d6, d7, d8, d9};
    if (c >= '0' && c <= '9') return digits[c - '0'];
    switch (c) {
        case '.': return dot; case '-': return dash; case '/': return slash; case 'k': return k; case 'm': return m;
        case 'h': return h; case 'x': return x; case 'r': return r; case 'p': return p;
    }
    return none;
}
inline int advance(char c, int dot = 6) { return c == '.' ? dot : 20; }  // in quarter grid units; dot: room for a decimal point
inline int text_width(const char* t, int unit, int dot = 6) { int n = -4; for (; *t; ++t) n += advance(*t, dot); return n * unit / 4; }

// distance of a point to a stroke, everything in 1/16 pixel
inline int away(int px, int py, int ax, int ay, int bx, int by) {
    const int dx = bx - ax, dy = by - ay, size = dx * dx + dy * dy;
    int t = size ? ((px - ax) * dx + (py - ay) * dy) / (size / 256 + 1) : 0;
    t = t < 0 ? 0 : t > 256 ? 256 : t;
    const int ex = px - ax - dx * t / 256, ey = py - ay - dy * t / 256;
    return m_frame::root(ex * ex + ey * ey);
}
// colour over what is there; cover 0..256. The alpha channel collects how much of the map is hidden.
inline void over(uint8_t* p, unsigned rgb, int cover) {
    if (cover <= 0) return;
    for (int c = 0; c < 3; ++c) p[c] = m_frame::byte(p[c] + (int(rgb >> (8 * c) & 255) - p[c]) * cover / 256);
    p[3] = m_frame::byte(p[3] + (255 - p[3]) * cover / 256);
}
// text centred on cx, cy (pixels), leaning forward by one in lean (0: upright); unit (grid) and half (stroke) in 1/16 pixel
inline void text(uint8_t* to, int width, int rows, const char* t, int cx, int cy, int unit, int half, unsigned rgb, int lean = 7, int dot = 6) {
    int begin = cx * 16 - text_width(t, unit, dot) / 2;
    for (; *t; begin += advance(*t, dot) * unit / 4, ++t) {
        const int left = begin + (*t == '.' ? (dot - 6) * unit / 8 : 0);
        const signed char* const s = strokes(*t);
        const int top = cy * 16 - 3 * unit, x0 = (left - half) / 16 - 4, x1 = (left + 4 * unit + half) / 16 + 5;
        for (int y = (top - half) / 16 - 1; y <= (top + 8 * unit + half) / 16 + 1; ++y) for (int x = x0; x <= x1; ++x) {
            if (x < 0 || y < 0 || x >= width || y >= rows) continue;
            const int py = y * 16 + 8 - top, px = x * 16 + 8 - left - (lean ? (3 * unit - py) / lean : 0);
            int near = 1 << 14;
            for (const signed char* q = s; *q != -2;) {
                if (*q == -1) { ++q; continue; }
                if (q[2] < 0) { q += 2; continue; }
                const int d = away(px, py, q[0] * unit, q[1] * unit, q[2] * unit, q[3] * unit);
                if (d < near) near = d;
                q += 2;
            }
            const int cover = (half + 8 - near) * 16;
            if (cover > 0) over(to + (y * width + x) * 4, rgb, cover > 256 ? 256 : cover);
        }
    }
}

// the blade: its distance from the outer edge in 1/16 pixel, widest in the middle of the slot
inline int blade(int y) { const int t = y - 156; return 107 * 16 - 52 * 16 * t * t / (156 * 156); }
inline int row_of(int value, int top) { return Bottom - value * (Bottom - Top) / top; }

inline void panel(uint8_t* to, int side, bool lit) {  // Side x Rows, BGRA; alpha: how much of the map it hides
    memset(to, 0, Side * Rows * 4);
    for (int y = 0; y < Rows; ++y) {
        const int x = blade(y), t = y - 156, bow = 256 - 256 * t * t / (156 * 156);
        const int wide = 14 + bow * 176 / 256;  // of the silver blade, which lies outside x
        for (int p = 0; p < Side; ++p) {
            uint8_t* const pixel = to + (y * Side + (side ? Side - 1 - p : p)) * 4;
            const int at = p * 16 + 8, row = y * 16 + 8, d = at - x;
            // black behind the instrument, dark below the figures, then a soft edge to the map
            over(pixel, 0x000000, d <= 0 ? 256 : d < 38 * 16 ? 256 - d * 26 / (38 * 16) : d < 61 * 16 ? (61 * 16 - d) * 230 / (23 * 16) : 0);
            // the blue wing: a point at the outer edge, slanted sides, brighter above
            const int outer = (y < 156 ? 4 * 16 + (156 - y) * 16 * 30 / 126 : 4 * 16 + (y - 156) * 16 * 30 / 126), in = at - outer;
            if (y >= 30 && y <= 282 && in > 0 && d < -wide) {
                const int near = -wide - d < 10 * 16 ? (-wide - d) * 256 / (10 * 16) : 256;  // fades towards the blade
                const int light = (282 - y) * 150 / 252 + 60;
                over(pixel, 0x16406e, light * near / 256);
                if (y < 156 && in < 13 * 16) over(pixel, 0x5fb0f0, 40);
            }
            const int e1 = away(at, row, 4 * 16, 156 * 16, 34 * 16, 30 * 16), e2 = away(at, row, 34 * 16, 30 * 16, 62 * 16, 24 * 16);
            const int e3 = away(at, row, 4 * 16, 156 * 16, 34 * 16, 282 * 16), e4 = away(at, row, 34 * 16, 282 * 16, 62 * 16, 288 * 16);
            const int up = e1 < e2 ? e1 : e2, low = e3 < e4 ? e3 : e4;
            if (d < -wide) { over(pixel, 0x5fb0f0, (18 - up) * 14 > 230 ? 230 : (18 - up) * 14); over(pixel, 0x2c5f8e, (17 - low) * 14 > 210 ? 210 : (17 - low) * 14); }
            // the blade: polished silver, dark towards the outside; the outer part fills with red
            const int left = d + wide, solid = left < 0 ? left * 16 + 128 : d > 0 ? 128 - d * 16 : 256;
            if (solid > 0) {
                const int k = left < 0 ? 0 : left > wide ? 256 : left * 256 / wide;  // 0 outside .. 256 at the edge
                const int tone = k < 150 ? 58 + k * 60 / 150 : 118 + (k - 150) * 122 / 106;
                over(pixel, unsigned(tone * 15 / 16) << 16 | unsigned(tone) << 8 | unsigned(tone + tone / 16), solid > 256 ? 256 : solid);
                if (lit && k < 150) over(pixel, k < 60 ? 0xd8251c : 0xff4335, (solid > 256 ? 256 : solid) * (k > 134 ? (150 - k) * 16 : 256) / 256);
            }
            if (lit && left < 0 && left > -12 * 16) over(pixel, 0xff3020, (12 * 16 + left) * (12 * 16 + left) / 330 * bow / 256);
            const int fine = d > 60 ? d - 60 : 60 - d;
            if (fine < 20) over(pixel, 0xe6edf5, (20 - fine) * 12);
        }
    }
    const int top = side ? 7000 : 250, step = side ? 500 : 10, big = side ? 1000 : 50;
    for (int v = 0; v <= top; v += step) {
        const int y = row_of(v, top), start = blade(y) / 16 + 4, length = v % big ? 5 : 9;
        for (int p = start; p < start + length; ++p) {
            uint8_t* const pixel = to + (y * Side + (side ? Side - 1 - p : p)) * 4;
            over(pixel, v % big ? 0x8a95a2 : 0xf0f4f8, 256);
        }
        if (v % big) continue;
        char label[4]; int n = 0; const int shown = side ? v / 1000 : v;
        if (shown >= 100) label[n++] = char('0' + shown / 100);
        if (shown >= 10) label[n++] = char('0' + shown / 10 % 10);
        label[n++] = char('0' + shown % 10); label[n] = 0;
        const int middle = start + 13 + text_width(label, 27) / 32;
        text(to, Side, Rows, label, side ? Side - 1 - middle : middle, y, 27, 15, 0xffffff);
    }
    text(to, Side, Rows, side ? "x1000 rpm" : "km/h", side ? Side - 1 - NumberX : NumberX, 192, side ? 21 : 26, 11, 0xa9c4de);
}

// ID8: the outer edge of the copper band in 1/16 pixel, a point in the middle of the slot; the band is Band wide
enum { Band = 47 };
inline int angle(int y) { const int t = y < 156 ? 156 - y : y - 156; return 4 * 16 + t * 16 * 62 / 134; }
inline unsigned mix(unsigned a, unsigned b, int t) {  // t 0..256
    unsigned out = 0;
    for (int c = 0; c < 24; c += 8) out |= unsigned(int(a >> c & 255) + (int(b >> c & 255) - int(a >> c & 255)) * t / 256) << c;
    return out;
}
inline void panel8(uint8_t* to, int side, bool lit) {  // as panel()
    memset(to, 0, Side * Rows * 4);
    for (int y = 0; y < Rows; ++y) {
        const int out = angle(y), in = out + Band * 16, t = y < 156 ? 156 - y : y - 156;
        const int solid = 143 * 16 - t * 16 * 26 / 156;  // the map starts behind the figures
        for (int p = 0; p < Side; ++p) {
            uint8_t* const pixel = to + (y * Side + (side ? Side - 1 - p : p)) * 4;
            const int at = p * 16 + 8, fade = solid + 24 * 16 - at;
            over(pixel, 0x05070a, at < solid ? 250 : fade > 0 ? fade * 250 / (24 * 16) : 0);
            if (y >= Top && y <= Bottom) {
                const int a = at - out + 8, b = in - at + 8, cover = a < b ? a * 16 : b * 16;
                if (cover > 0) {
                    // light falls on the point: pale above it, warm copper below, dark towards both ends
                    unsigned rgb = y < 156 ? mix(0xf3d3b8, 0x5d4c43, t * 256 / 134) : t < 60 ? mix(0xdfa67d, 0xa9683f, t * 256 / 60) : mix(0xa9683f, 0x3a2219, (t - 60) * 256 / 74);
                    if (at > out + 19 * 16) rgb = mix(rgb, 0xffffff, 24);  // the lighter inner facet
                    if (!lit) rgb = mix(rgb, 0x07090c, 188);
                    over(pixel, rgb, cover > 256 ? 256 : cover);
                }
            }
            // the bright line along the inner edge, with its glow
            const int e1 = away(at, y * 16 + 8, 55 * 16, 156 * 16, 117 * 16, Top * 16), e2 = away(at, y * 16 + 8, 55 * 16, 156 * 16, 117 * 16, Bottom * 16);
            const int e = e1 < e2 ? e1 : e2;
            if (e < 9 * 16) { const int g = 9 * 16 - e; over(pixel, 0xffb98a, g * g / 220); }
            if (e < 24) over(pixel, 0xffe2c9, (24 - e) * 16 > 256 ? 256 : (24 - e) * 16);
        }
    }
    const int top = side ? 7000 : 250, step = side ? 500 : 10, big = side ? 1000 : 50;
    for (int v = 0; v <= top; v += step) {
        const int y = row_of(v, top), start = angle(y) / 16 + 2, length = v % big ? 4 : 8;
        for (int p = start; p < start + length; ++p) over(to + (y * Side + (side ? Side - 1 - p : p)) * 4, 0xffffff, v % big ? 130 : 256);
        if (v % big) continue;
        char label[4]; int n = 0; const int shown = side ? v / 1000 : v;
        if (shown >= 100) label[n++] = char('0' + shown / 100);
        if (shown >= 10) label[n++] = char('0' + shown / 10 % 10);
        label[n++] = char('0' + shown % 10); label[n] = 0;
        // the end figures move inside the band, which ends at Top and Bottom
        const int row = y < Top + 10 ? Top + 10 : y > Bottom - 10 ? Bottom - 10 : y, middle = angle(row) / 16 + 27;
        text(to, Side, Rows, label, side ? Side - 1 - middle : middle, row, 26, 13, 0xffffff, 0);
    }
    text(to, Side, Rows, side ? "x1000 rpm" : "km/h", side ? Side - 1 - number_x(Id8) : number_x(Id8), 190, side ? 20 : 25, 10, 0xc9b8ab, 0);
}
inline void panel(uint8_t* to, int side, bool lit, int kind) { if (kind == Id8) panel8(to, side, lit); else panel(to, side, lit); }

inline void number(uint8_t* tile, const char* t, int kind) {
    memset(tile, 0, TileW * TileH * 4);
    text(tile, TileW, TileH, t, TileW / 2, TileH / 2, NumberUnit, number_half(kind), 0xffffff, lean(kind));
}
inline void write_value(char* t, int side, int value) {  // km/h, or thousands of rpm with one decimal
    if (value < 0) { t[0] = t[1] = '-'; t[2] = 0; return; }
    int n = 0;
    if (side) {
        const int tenths = value / 100 > 99 ? 99 : value / 100;
        t[n++] = char('0' + tenths / 10); t[n++] = '.'; t[n++] = char('0' + tenths % 10);
    } else {
        if (value > 999) value = 999;
        if (value >= 100) t[n++] = char('0' + value / 100);
        if (value >= 10) t[n++] = char('0' + value / 10 % 10);
        t[n++] = char('0' + value % 10);
    }
    t[n] = 0;
}
inline void blend(uint8_t* to, const uint8_t* from, int count) {  // from holds colour already weighted by its alpha
    for (int i = 0; i < count; ++i, to += 4, from += 4) {
        if (!from[3]) continue;
        const int rest = 255 - from[3];
        for (int c = 0; c < 3; ++c) { const int v = from[c] + to[c] * rest / 255; to[c] = uint8_t(v > 255 ? 255 : v); }
    }
}

// Draws both instruments into a finished 620 x 313 picture. fresh: the picture is new from the decoder; otherwise it is the
// one of the last call, and the map below the instruments comes from the copy kept then. One thread only.
inline void paint(uint8_t* picture, unsigned width, unsigned height, bool fresh, bool cluster, int left, int right, int kph, int rpm, int kind) {
    static uint8_t below[2][Side * Rows * 4], dark[2][Side * Rows * 4], lit[2][Side * Rows * 4], tile[2][TileW * TileH * 4];
    static char shown[2][8];
    static int drawn = -1;
    if (width != Width || height != Rows) return;
    if (drawn != kind) {
        for (int s = 0; s < 2; ++s) { panel(dark[s], s, false, kind); panel(lit[s], s, true, kind); shown[s][0] = 0; }
        drawn = kind;
    }
    for (int s = 0; s < 2; ++s) {
        const int level = s ? right : left, value = s ? rpm : kph;
        const int edge = level > 0 && value >= 0 ? Bottom - level * (Bottom - Top) / 256 : Rows;
        char now[8]; write_value(now, s, value);
        if (strcmp(now, shown[s])) { strcpy(shown[s], now); number(tile[s], now, kind); }
        for (int y = 0; y < Rows; ++y) {
            uint8_t* const row = picture + (y * Width + (s ? Width - Side : 0)) * 4;
            uint8_t* const kept = below[s] + y * Side * 4;
            if (fresh) memcpy(kept, row, Side * 4); else memcpy(row, kept, Side * 4);
            if (!cluster) continue;
            blend(row, (y >= edge ? lit[s] : dark[s]) + y * Side * 4, Side);
            if (edge < Rows && y >= edge - 1 && y < edge + 2) {  // the needle across the blade; none without a value
                const int x = blade(y) / 16, outer = angle(y) / 16;
                const int from = kind == Id8 ? outer : x - (y == edge ? 24 : 15), end = kind == Id8 ? outer + Band + (y == edge ? 9 : 5) : x + (y == edge ? 12 : 7);
                for (int p = from; p < end && p < Side; ++p) memset(row + (s ? Side - 1 - p : p) * 4, 255, 3);
            }
            const int in = y - TileY;
            if (in >= 0 && in < TileH) blend(row + ((s ? Side - 1 - number_x(kind) : number_x(kind)) - TileW / 2) * 4, tile[s] + in * TileW * 4, TileW);
        }
    }
}
}  // namespace cockpit
