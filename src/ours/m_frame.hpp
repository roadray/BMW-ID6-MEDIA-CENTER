// m_frame.hpp - optional frame in the two empty side bars of the cluster map (libmapplayer-m.so only).
// Designs: M (three M stripes), ID8 (copper angled lines), Toro (orange stripes); chosen with MAP_FRAME=m|id8|toro.
// Drawn only in the PaddingX columns left and right of the picture: the map itself is never touched, and the HUD
// picture, which is sampled from the map area alone, never shows them.
#pragma once
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

namespace m_frame {
enum Style { M = 0, Id8 = 1, Toro = 2 };
enum { Stripe = 9, Gap = 2, Pitch = Stripe + Gap, Bands = 3 * Pitch - Gap, Margin = 5 };

inline Style style_from(const char* name) {  // anything unknown: M
    return name && !strcmp(name, "id8") ? Id8 : name && !strcmp(name, "toro") ? Toro : M;
}
inline Style chosen() {
    static int style = -1;  // read once; only the capture thread draws
    if (style < 0) style = style_from(getenv("MAP_FRAME"));
    return Style(style);
}

// columns from..to (1/256 pixel) of one side bar in one colour, smooth edges; mirrored counts from the bar's right end
inline void band(uint8_t* bar, unsigned pad, bool mirrored, unsigned from, unsigned to, const uint8_t* color) {
    for (unsigned x = 0; x < pad; ++x) {
        const unsigned left = x * 256 > from ? x * 256 : from;
        const unsigned right = (x + 1) * 256 < to ? (x + 1) * 256 : to;
        if (right <= left) continue;
        uint8_t* pixel = bar + (mirrored ? pad - 1 - x : x) * 4;
        for (unsigned c = 0; c < 3; ++c) pixel[c] = uint8_t(color[c] * (right - left) >> 8);
    }
}

// a line that comes in from the map edge at row `top`, runs straight from row `bend`, and goes back symmetrically
struct Angle { unsigned top, bend, inner_x, outer_x, straight, slanted; uint8_t color[3]; };  // widths in 1/256 pixel

// one packed BGRA row; pad = columns on each side, y of height
inline void draw_row(uint8_t* row, unsigned width, unsigned pad, unsigned y, unsigned height, Style style) {
    static const uint8_t stripes[2][3][3] = {{{0xff, 0xc4, 0x81}, {0xa8, 0x58, 0x16}, {0x2e, 0x22, 0xe7}},   // M: B, G, R
                                             {{0x47, 0xb3, 0xff}, {0x00, 0x7a, 0xff}, {0x1e, 0x1e, 0xc8}}};  // Toro
    static const Angle lines[2] = {{8, 62, 43, 12, 1280, 1476, {0x5b, 0x8a, 0xc9}},
                                   {34, 68, 43, 25, 768, 869, {0x33, 0x4a, 0x6d}}};
    if (pad < 49 || width < 2 * pad || height < 200 || y >= height) return;
    uint8_t* const bars[2] = {row, row + (width - pad) * 4};
    if (style == Id8) {
        const unsigned from_end = y < height - 1 - y ? y : height - 1 - y;  // same shape from above and below
        for (unsigned i = 0; i < 2; ++i) {
            const Angle& a = lines[i];
            if (from_end < a.top) continue;
            const bool bent = from_end < a.bend;
            const unsigned center = bent ? a.inner_x * 256 - (a.inner_x - a.outer_x) * 256 * (from_end - a.top) / (a.bend - a.top)
                                         : a.outer_x * 256;
            const unsigned half = (bent ? a.slanted : a.straight) / 2;
            band(bars[0], pad, false, center - half, center + half, a.color);
            band(bars[1], pad, true, center - half, center + half, a.color);
        }
        return;
    }
    // stripes: they lean to the right going up
    const unsigned travel = (pad - Bands - 2 * Margin) * 256;
    const unsigned start = Margin * 256 + travel * (height - 1 - y) / (height - 1);
    for (unsigned side = 0; side < 2; ++side)
        for (unsigned i = 0; i < 3; ++i)
            band(bars[side], pad, false, start + i * Pitch * 256, start + (i * Pitch + Stripe) * 256, stripes[style == Toro][i]);
}
}  // namespace m_frame
