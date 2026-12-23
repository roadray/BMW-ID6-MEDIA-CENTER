// m_frame.hpp - optional M-style stripes in the two empty side bars of the cluster map (libmapplayer-m.so only).
// Drawn only in the PaddingX columns left and right of the picture: the map itself is never touched, and the HUD
// picture, which is sampled from the map area alone, never shows them.
#pragma once
#include <stdint.h>

namespace m_frame {
enum { Stripe = 9, Gap = 2, Pitch = Stripe + Gap, Bands = 3 * Pitch - Gap, Margin = 5 };

// one packed BGRA row; pad = columns on each side, y of height
inline void draw_row(uint8_t* row, unsigned width, unsigned pad, unsigned y, unsigned height) {
    static const uint8_t color[3][3] = {{0xff, 0xc4, 0x81}, {0xa8, 0x58, 0x16}, {0x2e, 0x22, 0xe7}};  // B, G, R
    if (pad < unsigned(Bands + 2 * Margin) || width < 2 * pad || height < 2 || y >= height) return;
    // the stripes lean to the right going up; 1/256 pixel steps give smooth edges
    const unsigned travel = (pad - Bands - 2 * Margin) * 256;
    const unsigned start = Margin * 256 + travel * (height - 1 - y) / (height - 1);
    for (unsigned side = 0; side < 2; ++side) {
        uint8_t* bar = row + (side ? width - pad : 0) * 4;
        for (unsigned x = 0; x < pad; ++x)
            for (unsigned band = 0; band < 3; ++band) {
                const unsigned from = start + band * Pitch * 256, to = from + Stripe * 256;
                const unsigned left = x * 256 > from ? x * 256 : from;
                const unsigned right = (x + 1) * 256 < to ? (x + 1) * 256 : to;
                if (right <= left) continue;
                for (unsigned c = 0; c < 3; ++c) bar[x * 4 + c] = uint8_t(color[band][c] * (right - left) >> 8);
            }
    }
}
}  // namespace m_frame
