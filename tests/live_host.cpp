// Host test of the moving ID7 frame (src/ours/live.hpp, m_frame::paint_live): used by build/selftest_live.sh.
#include <stdlib.h>
#include <signal.h>
#include <vector>
#include "ours/m_frame.hpp"
#include "ours/live.hpp"
#include "ours/cockpit.hpp"
#include "ours/hud.hpp"
static int gateway_answer(const char* text, uint8_t kind) {
    std::vector<uint8_t> r(6, 0); r[5] = kind; r.insert(r.end(), text, text + strlen(text)); return live::is_gateway(&r[0], int(r.size()));
}
static unsigned lit_rows(const std::vector<uint8_t>& p, const std::vector<uint8_t>& dark, int side) {
    unsigned n = 0;
    for (int y = 0; y < 313; ++y) if (memcmp(&p[(y * 620 + (side ? 571 : 0)) * 4], &dark[(y * 620 + (side ? 571 : 0)) * 4], 49 * 4)) ++n;
    return n;
}
int main(int c, char** v) {
    signal(SIGPIPE, SIG_IGN);
    if (!strcmp(v[1], "tags"))
        return printf("%d%d%d%d\n", gateway_answer("DIAGADR10BMWMAC", 0x11), gateway_answer("DIAGADR63BMW", 0x11), gateway_answer("DIAGADR101", 0x11), gateway_answer("DIAGADR10", 0x12)) < 0;
    if (!strcmp(v[1], "paint")) {
        std::vector<uint8_t> dark(620 * 313 * 4 + 16, 0x55), p;
        m_frame::paint_live(&dark[0], 620, 313, -1, -1);
        unsigned map = 0, past = 0, last = 0, order = 1;
        for (int level = 0; level <= 256; level += 8) {
            p.assign(620 * 313 * 4 + 16, 0x55);
            m_frame::paint_live(&p[0], 620, 313, level, 256 - level);
            for (int y = 0; y < 313; ++y) for (int x = 49 * 4; x < 571 * 4; ++x) map += p[y * 620 * 4 + x] != 0x55;
            for (int i = 0; i < 16; ++i) past += p[620 * 313 * 4 + i] != 0x55;
            const unsigned n = lit_rows(p, dark, 0); if (n < last) order = 0; last = n;
            if (level == 128 && c > 2) {
                FILE* f = fopen(v[2], "wb"); fprintf(f, "P6 620 313 255\n");
                for (int i = 0; i < 620 * 313; ++i) { fputc(p[i * 4 + 2], f); fputc(p[i * 4 + 1], f); fputc(p[i * 4], f); }
                fclose(f);
            }
        }
        p.assign(620 * 313 * 4 + 16, 0x55); m_frame::paint_live(&p[0], 620, 313, 0, 256);
        printf("map %u past %u rising %u zero %u full %u\n", map, past, order, lit_rows(p, dark, 0), lit_rows(p, dark, 1) > 300);
        return 0;
    }
    if (!strcmp(v[1], "cockpit")) {  // cockpit <kph> <rpm> <file> [1: ID8]: over a grey-blue map with lines
        const int kph = atoi(v[2]), rpm = atoi(v[3]), kind = c > 5 ? atoi(v[5]) : 0;
        std::vector<uint8_t> map(620 * 313 * 4 + 16, 0x55), p, hud;
        for (int y = 0; y < 313; ++y) for (int x = 0; x < 620; ++x) {
            uint8_t* q = &map[(y * 620 + x) * 4]; const bool side = x < 49 || x >= 571, road = (x + y / 3) % 90 < 6 || (y + x / 8) % 70 < 5;
            q[0] = side ? 0 : road ? 98 : 58; q[1] = side ? 0 : road ? 86 : 46; q[2] = side ? 0 : road ? 78 : 38; q[3] = 255;
        }
        p = map;
        cockpit::paint(&p[0], 620, 313, true, true, live::Bars::follow(-1, kph, live::TopKph), live::Bars::follow(-1, rpm, live::TopRpm), kph, rpm, kind);
        const std::vector<uint8_t> first = p;
        for (int i = 0; i < 5; ++i) cockpit::paint(&p[0], 620, 313, false, true, live::Bars::follow(-1, kph, live::TopKph), live::Bars::follow(-1, rpm, live::TopRpm), kph, rpm, kind);
        unsigned middle = 0, past = 0, alpha = 0;
        for (int y = 0; y < 313; ++y) for (int x = 0; x < 620; ++x) {
            if (x >= cockpit::Side && x < 620 - cockpit::Side) middle += memcmp(&p[(y * 620 + x) * 4], &map[(y * 620 + x) * 4], 4) != 0;
            alpha += p[(y * 620 + x) * 4 + 3] != 255;
        }
        for (int i = 0; i < 16; ++i) past += p[620 * 313 * 4 + i] != 0x55;
        hud = p; cockpit::paint(&hud[0], 620, 313, false, false, 10, 10, 1, 1, kind);
        if (c > 4) { FILE* f = fopen(v[4], "wb"); fprintf(f, "P6 620 313 255\n"); for (int i = 0; i < 620 * 313; ++i) { fputc(p[i * 4 + 2], f); fputc(p[i * 4 + 1], f); fputc(p[i * 4], f); } fclose(f); }
        printf("middle %u past %u alpha %u repeat %d hud %d\n", middle, past, alpha, p == first, hud == map);
        return 0;
    }
    if (!strcmp(v[1], "sheet")) {  // sheet <file>: raw BGRA, 336 wide, 738 rows for each kind: both panels dark, both lit, then 12 characters in cells of 50 x 56
        FILE* f = fopen(v[2], "wb"); std::vector<uint8_t> a(cockpit::Side * 313 * 4), b(a);
        for (int kind = 0; kind < cockpit::Kinds; ++kind) {
        for (int on = 0; on < 2; ++on) { cockpit::panel(&a[0], 0, on, kind); cockpit::panel(&b[0], 1, on, kind);
            for (int y = 0; y < 313; ++y) { fwrite(&a[y * 672], 1, 672, f); fwrite(&b[y * 672], 1, 672, f); } }
        std::vector<uint8_t> g(336 * 112 * 4, 0); const char* const all = "0123456789.-";
        for (int i = 0; i < 12; ++i) { const char t[2] = {all[i], 0}; cockpit::text(&g[0], 336, 112, t, 25 + i % 6 * 50, 28 + i / 6 * 56, cockpit::NumberUnit, cockpit::number_half(kind), 0xffffff, cockpit::lean(kind)); }
        fwrite(&g[0], 1, g.size(), f); }
        fclose(f); return 0;
    }
    if (!strcmp(v[1], "hud")) {  // hud <id7|id8|bar> <kph> <rpm> <file>: over a grey map, in a wider buffer as on the unit
        const int kph = atoi(v[3]), rpm = atoi(v[4]), stride = 800 * 4; const hud::Values now = {hud::kind_from(v[2]), live::Bars::follow(-1, kph, live::TopKph), live::Bars::follow(-1, rpm, live::TopRpm), kph, rpm};
        std::vector<uint8_t> map(stride * 162, 0x55), p; for (size_t i = 3; i < map.size(); i += 4) map[i] = 255;
        hud::values() = now; p = map; hud::paint(&p[stride], stride); const std::vector<uint8_t> first = p; p = map; hud::paint(&p[stride], stride);
        unsigned outside = 0, kept = 0, clear = 0;
        for (int y = 0; y < 162; ++y) for (int x = 0; x < 800; ++x) {
            const bool same = !memcmp(&p[y * stride + x * 4], &map[y * stride + x * 4], 4);
            if (y == 0 || y == 161 || x >= 277) outside += !same; else if (y <= hud::BarFrom) kept += same;
            clear += p[y * stride + x * 4 + 3] != 255;
        }
        printf("outside %u clear %u repeat %d map %s\n", outside, clear, p == first, kept == 277u * hud::BarFrom ? "kept" : kept ? "partly" : "replaced");
        FILE* f = fopen(v[5], "wb"); fprintf(f, "P6 277 160 255\n"); for (int y = 1; y < 161; ++y) for (int x = 0; x < 277; ++x) for (int c = 2; c >= 0; --c) fputc(p[y * stride + x * 4 + c], f);
        fclose(f); return 0;
    }
    // read <port> <milliseconds>: follow the gateway, print each change of the bars
    live::target().ip = 0x7f000001; live::target().port = unsigned(atoi(v[2]));
    live::Bars bars = {-1, -1, 0, -1, -1}; unsigned draws = 0;
    live::start();
    const uint32_t begin = live::now_ms(), end = begin + unsigned(atoi(v[3]));
    while (int32_t(live::now_ms() - end) < 0) {
        const uint32_t now = live::now_ms();
        if (bars.due(now)) { ++draws; printf("%u rpm %d kph %d bars %d %d\n", now - begin, live::shared().rpm.get(now), live::shared().kph.get(now), bars.left, bars.right); fflush(stdout); }
        usleep(20000);
    }
    printf("draws %u last bars %d %d state %d\n", draws, bars.left, bars.right, live::shared().state);
    return 0;
}
