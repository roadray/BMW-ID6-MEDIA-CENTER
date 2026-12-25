// hud.hpp - MAP_HUD=id7, id8 or bar (libmapplayer-m.so only): engine speed and road speed in the windshield HUD's map window.
// id7 and id8 take the place of the map there; bar keeps the map and adds a rev bar below it. The cluster is not concerned.
// It is drawn into the finished HUD picture (277 x 160) of the same factory video channel as the map, so it shows only while
// the iPhone sends a map. Black is clear on the windshield. Values come from live.hpp; without fresh ones "--" and dark blades.
// That a G30 HUD shows such a picture was first reported by ryseek's Sport HUD (github.com/ryseek/sport-hud); no code of it is used.
#pragma once
#include "cockpit.hpp"

namespace hud {
enum { Width = 277, Rows = 160, Top = 12, Bottom = 148, Mid = 80, Band = 26, BarFrom = 138, TileW = 108, TileH = 48 };
enum Kind { None = -1, Id7 = 0, Id8, Bar, Kinds };
inline int kind_from(const char* name) {  // anything unknown: the map alone
    static const char* const names[Kinds] = {"id7", "id8", "bar"};
    for (int i = 0; name && i < Kinds; ++i) if (!strcmp(name, names[i])) return i;
    return None;
}
struct Values { int kind, left, right, kph, rpm; };  // left, right: 0..256, -1: none (as live::Bars)
inline Values& values() { static Values v = {None, -1, -1, -1, -1}; return v; }

// distances from the outer edge in 1/16 pixel
inline int blade(int y) { const int t = y - Mid; return 58 * 16 - 34 * 16 * t * t / (72 * 72); }
inline int angle(int y) { const int t = y < Mid ? Mid - y : y - Mid; return 3 * 16 + t * 16 * 27 / 68; }

inline void scale(uint8_t* to, int side, int kind) {
    const int top = side ? 7000 : 250, step = side ? 500 : 25, big = side ? 1000 : 50;
    for (int v = 0; v <= top; v += step) {
        const int y = Bottom - v * (Bottom - Top) / top, start = (kind == Id8 ? angle(y) / 16 + 1 : blade(y) / 16 + 4), length = v % big ? 3 : 5;
        for (int p = start; p < start + length; ++p) cockpit::over(to + (y * Width + (side ? Width - 1 - p : p)) * 4, 0xffffff, v % big ? 150 : 256);
        if (v % big) continue;
        char label[4]; int n = 0; const int shown = side ? v / 1000 : v;
        if (shown >= 100) label[n++] = char('0' + shown / 100);
        if (shown >= 10) label[n++] = char('0' + shown / 10 % 10);
        label[n++] = char('0' + shown % 10); label[n] = 0;
        const int unit = kind == Id8 ? 17 : 20, row = kind != Id8 ? y : y < Top + 7 ? Top + 7 : y > Bottom - 7 ? Bottom - 7 : y;
        const int middle = kind == Id8 ? angle(row) / 16 + 16 : start + 9 + cockpit::text_width(label, unit) / 32;
        cockpit::text(to, Width, Rows, label, side ? Width - 1 - middle : middle, row, unit, 11, 0xffffff, cockpit::lean(kind));
    }
}
// one instrument layer of the whole picture, BGRA weighted by its alpha
inline void layer(uint8_t* to, int kind, bool lit) {
    memset(to, 0, Width * Rows * 4);
    for (int side = 0; side < 2; ++side) {
        for (int y = 4; y < Rows - 4; ++y) for (int p = 0; p < 110; ++p) {
            uint8_t* const pixel = to + (y * Width + (side ? Width - 1 - p : p)) * 4;
            const int at = p * 16 + 8, t = y < Mid ? Mid - y : y - Mid;
            if (kind == Id7) {
                const int d = at - blade(y), bow = 256 - 256 * t * t / (76 * 76), wide = 10 + bow * 132 / 256, left = d + wide;
                const int solid = left < 0 ? left * 16 + 128 : d > 0 ? 128 - d * 16 : 256;
                if (solid > 0) {
                    const int k = left < 0 ? 0 : left > wide ? 256 : left * 256 / wide, tone = k < 160 ? 54 + k * 50 / 160 : 130 + (k - 160) * 110 / 96;
                    cockpit::over(pixel, unsigned(tone * 15 / 16) << 16 | unsigned(tone) << 8 | unsigned(tone + tone / 16), solid > 256 ? 256 : solid);
                    if (lit && k < 160) cockpit::over(pixel, 0xff3a2c, (solid > 256 ? 256 : solid) * (k > 144 ? (160 - k) * 16 : 256) / 256);
                }
                if (lit && left < 0 && left > -10 * 16) cockpit::over(pixel, 0xff3020, (10 * 16 + left) * (10 * 16 + left) / 260 * bow / 256);
                const int fine = d > 44 ? d - 44 : 44 - d;
                if (fine < 18) cockpit::over(pixel, 0xffffff, (18 - fine) * 13);
            } else {
                const int out = angle(y), a = at - out + 8, b = out + Band * 16 - at + 8, cover = a < b ? a * 16 : b * 16;
                if (y >= Top && y <= Bottom && cover > 0) {
                    unsigned rgb = y < Mid ? cockpit::mix(0xf3d3b8, 0x8a7468, t * 256 / 68) : cockpit::mix(0xe0a67c, 0x7a4629, t * 256 / 68);
                    if (!lit) rgb = cockpit::mix(rgb, 0x000000, 196);
                    cockpit::over(pixel, rgb, cover > 256 ? 256 : cover);
                }
                const int tip = 32 * 16, end = 59 * 16;
                const int e1 = cockpit::away(at, y * 16 + 8, tip, Mid * 16, end, Top * 16), e2 = cockpit::away(at, y * 16 + 8, tip, Mid * 16, end, Bottom * 16);
                const int e = e1 < e2 ? e1 : e2;
                if (e < 24) cockpit::over(pixel, 0xffe2c9, (24 - e) * 16 > 256 ? 256 : (24 - e) * 16);
            }
        }
        scale(to, side, kind);
    }
    cockpit::text(to, Width, Rows, "km/h", Width / 2, 92, 22, 11, 0xd0d8e0, cockpit::lean(kind));
    cockpit::text(to, Width, Rows, "x1000 rpm", Width / 2, 143, 17, 10, 0xd0d8e0, cockpit::lean(kind));
}

struct Tile { char shown[8]; uint8_t pixels[TileW * TileH * 4]; };
inline void figure(uint8_t* picture, int stride, Tile& tile, int side, int value, int cx, int cy, int unit, int half, int lean) {
    char now[8]; cockpit::write_value(now, side, value);
    if (strcmp(now, tile.shown)) {
        strcpy(tile.shown, now); memset(tile.pixels, 0, sizeof(tile.pixels));
        cockpit::text(tile.pixels, TileW, TileH, now, TileW / 2, TileH / 2, unit, half, 0xffffff, lean, 11);
    }
    for (int y = 0; y < TileH; ++y) {
        const int row = cy - TileH / 2 + y;
        if (row >= 0 && row < Rows) cockpit::blend(picture + row * stride + (cx - TileW / 2 < 0 ? 0 : cx - TileW / 2 + TileW > Width ? Width - TileW : cx - TileW / 2) * 4, tile.pixels + y * TileW * 4, TileW);
    }
}

// into the finished HUD picture; stride in bytes. One thread only.
inline void paint(uint8_t* memory, int stride) {
    static uint8_t dark[Width * Rows * 4], lit[Width * Rows * 4];
    static Tile speed, revs;
    static uint8_t whole[Width * Rows * 4];
    static int drawn = None;
    const Values v = values();
    if (v.kind == None) return;
    if (drawn != v.kind) {
        if (v.kind != Bar) { layer(dark, v.kind, false); layer(lit, v.kind, true); }
        speed.shown[0] = revs.shown[0] = 0; drawn = v.kind;
    }
    if (v.kind == Bar) {  // the map stays; the rows from BarFrom on are the bar's
        const int end = v.right < 0 || v.rpm < 0 ? -1 : 10 + v.right * 204 / 256;
        for (int y = BarFrom; y < Rows; ++y) {
            uint8_t* const line = whole + (y - BarFrom) * Width * 4;
            for (int x = 0; x < Width; ++x) {
                uint8_t* const p = line + x * 4; p[0] = p[1] = p[2] = 0; p[3] = 255;
                if (x < 10 || x > 214) continue;
                const bool tick = (x - 10) * 7 % 204 < 7;  // every 1000 rpm
                if (y >= 145 && y < 154) { const unsigned c = tick ? 0x000000 : x <= end ? 0xffffff : 0x4a525c; p[0] = uint8_t(c); p[1] = uint8_t(c >> 8); p[2] = uint8_t(c >> 16); }
            }
        }
        // the figure's tile is higher than the bar: draw it over the bar's own rows only
        char now[8]; cockpit::write_value(now, 1, v.rpm);
        if (strcmp(now, revs.shown)) { strcpy(revs.shown, now); memset(revs.pixels, 0, sizeof(revs.pixels)); cockpit::text(revs.pixels, TileW, TileH, now, TileW / 2, TileH / 2, 38, 22, 0xffffff, 0, 11); }
        for (int y = 0; y < Rows - BarFrom; ++y) {
            uint8_t* const line = whole + y * Width * 4;
            cockpit::blend(line + (Width - 58) * 4, revs.pixels + ((y + TileH / 2 - 11) * TileW + TileW / 2 - 29) * 4, 58);
            memcpy(memory + (y + BarFrom) * stride, line, Width * 4);
        }
        return;
    }
    for (int y = 0; y < Rows; ++y) {
        uint8_t* const line = whole + y * Width * 4;
        for (int x = 0; x < Width; ++x) { line[x * 4] = line[x * 4 + 1] = line[x * 4 + 2] = 0; line[x * 4 + 3] = 255; }
        for (int s = 0; s < 2; ++s) {
            const int level = s ? v.right : v.left, value = s ? v.rpm : v.kph, half = s ? Width - Width / 2 : Width / 2, from = s ? Width / 2 : 0;
            const int edge = level > 0 && value >= 0 ? Bottom - level * (Bottom - Top) / 256 : Rows;
            cockpit::blend(line + from * 4, (y >= edge ? lit : dark) + (y * Width + from) * 4, half);
            if (edge < Rows && y >= edge - 1 && y < edge + 1) {  // the needle
                const int a = v.kind == Id8 ? angle(y) / 16 : blade(y) / 16 - 13, b = v.kind == Id8 ? a + Band + 5 : a + 19;
                for (int p = a; p < b; ++p) memset(line + (s ? Width - 1 - p : p) * 4, 255, 3);
            }
        }
    }
    const int half = v.kind == Id8 ? 30 : 42, lean = cockpit::lean(v.kind);
    figure(whole, Width * 4, speed, 0, v.kph, Width / 2, 60, 98, half, lean);
    figure(whole, Width * 4, revs, 1, v.rpm, Width / 2, 121, 56, half * 5 / 8, lean);
    for (int y = 0; y < Rows; ++y) memcpy(memory + y * stride, whole + y * Width * 4, Width * 4);
}
}  // namespace hud
