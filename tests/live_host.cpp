// Host test of the moving ID7 frame (src/ours/live.hpp, m_frame::paint_live): used by build/selftest_live.sh.
#include <stdlib.h>
#include <signal.h>
#include <vector>
#include "ours/m_frame.hpp"
#include "ours/live.hpp"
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
    // read <port> <milliseconds>: follow the gateway, print each change of the bars
    live::target().ip = 0x7f000001; live::target().port = unsigned(atoi(v[2]));
    live::Bars bars = {-1, -1, 0}; unsigned draws = 0;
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
