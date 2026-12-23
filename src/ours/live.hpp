// live.hpp - engine speed and road speed for the moving ID7 frame (libmapplayer-m.so, MAP_FRAME=id7live only).
// Reads two standard OBD values (01 0C engine speed, 01 0D road speed) from the engine control unit through the car's own
// diagnostic gateway: HSFZ, TCP port 6801. Service 01 only ever reads; nothing is written to the car.
// The protocol, the gateway address and its discovery follow iDriveDeck (https://github.com/inotbarnacle/iDriveDeck),
// MIT License, Copyright (c) 2026 ID6 Apps contributors.
// Values older than Fresh milliseconds are never used: the bars go dark instead of standing still.
#pragma once
#include <stdint.h>
#include <string.h>
#include <stdio.h>
#include <errno.h>
#include <poll.h>
#include <fcntl.h>
#include <pthread.h>
#include <time.h>
#include <unistd.h>
#include <sys/socket.h>

namespace live {
enum { Fresh = 1200, Port = 6801, FindPort = 6811, Dme = 0x12, Tester = 0xf4, TopRpm = 7000, TopKph = 250 };
enum State { Off, NoGateway, NoAnswer, Reading };

inline uint32_t now_ms() {
    struct timespec t; memset(&t, 0, sizeof t);
    clock_gettime(CLOCK_MONOTONIC, &t);
    return uint32_t(t.tv_sec) * 1000u + uint32_t(t.tv_nsec / 1000000);
}

struct Value {  // one writer (the reader thread), any readers
    uint32_t number, at, valid;
    void set(unsigned v) {
        __atomic_store_n(&number, v, __ATOMIC_RELAXED);
        __atomic_store_n(&at, now_ms(), __ATOMIC_RELEASE);
        __atomic_store_n(&valid, 1u, __ATOMIC_RELEASE);
    }
    int get(uint32_t now) const {  // -1: never read, or too old
        if (!__atomic_load_n(&valid, __ATOMIC_ACQUIRE)) return -1;
        const uint32_t then = __atomic_load_n(&at, __ATOMIC_ACQUIRE);
        if (int32_t(now - then) > Fresh) return -1;
        return int(__atomic_load_n(&number, __ATOMIC_RELAXED));
    }
};
struct Shared { Value rpm, kph; int state; };
inline Shared& shared() { static Shared s; return s; }

struct Address { uint8_t b[16]; };
inline Address address(uint32_t ip, unsigned port) {
    Address a; memset(&a, 0, sizeof a);
#ifdef __QNXNTO__
    a.b[0] = 16; a.b[1] = 2;
#else
    a.b[0] = 2;
#endif
    a.b[2] = uint8_t(port >> 8); a.b[3] = uint8_t(port);
    for (int i = 0; i < 4; ++i) a.b[4 + i] = uint8_t(ip >> (24 - 8 * i));
    return a;
}

inline bool ready(int fd, short events, uint32_t end) {
    for (;;) {
        const int left = int32_t(end - now_ms());
        if (left <= 0) return false;
        struct pollfd p; p.fd = fd; p.events = events; p.revents = 0;
        const int r = poll(&p, 1, left);
        if (r < 0 && errno == EINTR) continue;
        return r > 0 && (p.revents & events);
    }
}
inline bool transfer(int fd, uint8_t* data, unsigned size, bool sending, uint32_t end) {
    while (size) {
        if (!ready(fd, sending ? POLLOUT : POLLIN, end)) return false;
        const int n = int(sending ? send(fd, data, size, 0) : recv(fd, data, size, 0));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return false;
        data += n; size -= unsigned(n);
    }
    return true;
}

inline int dial(uint32_t ip, unsigned port) {
    const int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    const Address a = address(ip, port);
    int error = 0; socklen_t size = sizeof error;
    fcntl(fd, F_SETFL, O_NONBLOCK);
    if (connect(fd, (const struct sockaddr*)&a, sizeof a) == 0) return fd;
    if (ready(fd, POLLOUT, now_ms() + 1000) && !getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &size) && !error) return fd;
    close(fd);
    return -1;
}

// The answer of a control unit to "who is there?": is it the diagnostic gateway (DIAGADR10, not DIAGADR100...)?
inline bool is_gateway(const uint8_t* reply, int size) {
    static const char tag[] = "DIAGADR10";
    const int n = int(sizeof tag) - 1;
    if (size < 6 || reply[4] != 0 || reply[5] != 0x11) return false;
    for (int i = 6; i + n <= size; ++i)
        if (!memcmp(reply + i, tag, n) && (i + n == size || reply[i + n] < '0' || reply[i + n] > '9')) return true;
    return false;
}
inline uint32_t find_gateway() {  // 0: none, or more than one
    const int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) return 0;
    static const uint8_t query[] = {0, 0, 0, 0, 0, 0x11};
    const Address all = address(0xa9feffffu, FindPort);
    int on = 1; uint32_t found = 0;
#ifdef __QNXNTO__
    setsockopt(fd, SOL_SOCKET, 0x0020 /* SO_BROADCAST */, &on, sizeof on);
#else
    setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &on, sizeof on);
#endif
    if (sendto(fd, query, sizeof query, 0, (const struct sockaddr*)&all, sizeof all) == int(sizeof query)) {
        const uint32_t end = now_ms() + 600;
        while (ready(fd, POLLIN, end)) {
            uint8_t reply[512]; Address from; socklen_t size = sizeof from;
            const int n = int(recvfrom(fd, reply, sizeof reply, 0, (struct sockaddr*)&from, &size));
            const uint32_t ip = uint32_t(from.b[4]) << 24 | uint32_t(from.b[5]) << 16 | uint32_t(from.b[6]) << 8 | from.b[7];
            if (n <= 0 || (ip >> 16) != 0xa9fe || !is_gateway(reply, n)) continue;
            if (found && found != ip) { found = 0; break; }
            found = ip;
        }
    }
    close(fd);
    return found;
}

// One standard OBD read. 1: value read, 0: refused by the control unit, -1: connection lost or no answer in time.
inline int ask(int fd, uint8_t pid, int bytes, unsigned& value) {
    uint8_t request[10] = {0, 0, 0, 4, 0, 1, Tester, Dme, 0x01, pid};
    const uint32_t end = now_ms() + 400;
    if (!transfer(fd, request, sizeof request, true, end)) return -1;
    for (;;) {
        uint8_t head[6], body[256];
        if (!transfer(fd, head, 6, false, end)) return -1;
        const uint32_t size = uint32_t(head[0]) << 24 | uint32_t(head[1]) << 16 | uint32_t(head[2]) << 8 | head[3];
        const unsigned kind = unsigned(head[4]) << 8 | head[5];
        if (size > sizeof body || !transfer(fd, body, size, false, end)) return -1;
        if (kind == 0x12) {  // "still there?"
            uint8_t alive[8] = {0, 0, 0, 2, 0, 0x13, 0, Tester};
            if (!transfer(fd, alive, sizeof alive, true, end)) return -1;
            continue;
        }
        if (kind != 1 || size < 4 || body[0] != Dme || body[1] != Tester) continue;  // the gateway's receipt, or not for us
        if (size == 5 && body[2] == 0x7f && body[3] == 0x01) {
            if (body[4] == 0x78) continue;  // answer follows
            return 0;
        }
        if (body[2] != 0x41 || body[3] != pid || int(size) != 4 + bytes) continue;
        value = bytes == 2 ? (unsigned(body[4]) << 8 | body[5]) : body[4];
        return 1;
    }
}

inline void state(int next) {  // one log line per change
    Shared& s = shared();
    if (s.state == next) return;
    s.state = next;
    printf("ID7LIVE %s\n", next == Reading ? "reading engine speed and road speed" : next == NoAnswer ? "gateway found, engine control unit does not answer"
                                                                                                     : "no diagnostic gateway reachable");
    fflush(0);
}

struct Target { uint32_t ip; unsigned port; };  // where to look first; the search runs only for the car's port
inline Target& target() { static Target t = {0xa9fe1503u /* 169.254.21.3 */, Port}; return t; }

inline void* reader(void*) {
    unsigned pause = 2000;
    for (;;) {
        int fd = dial(target().ip, target().port);
        if (fd < 0 && target().port == Port) { const uint32_t ip = find_gateway(); if (ip) fd = dial(ip, Port); }
        if (fd < 0) state(NoGateway);
        int misses = 0;
        for (unsigned turn = 0; fd >= 0; ++turn) {
            unsigned raw = 0; int got = ask(fd, 0x0c, 2, raw);
            if (got > 0) { shared().rpm.set(raw / 4); state(Reading); pause = 2000; }
            if (got >= 0 && turn % 2 == 0) {
                const int speed = ask(fd, 0x0d, 1, raw);
                if (speed > 0) { shared().kph.set(raw); state(Reading); }
                if (speed < 0) got = -1;
                else if (speed > 0) got = 1;
            }
            // after a missed answer the connection is opened anew, so that a late answer is never taken for the next one
            if (got < 0) { state(NoAnswer); break; }
            misses = got ? 0 : misses + 1;
            if (misses > 2) { state(NoAnswer); usleep(900000); }
            usleep(80000);
        }
        if (fd >= 0) close(fd);
        usleep(pause * 1000u);
        if (pause < 30000) pause += pause / 2;
    }
    return 0;
}
inline bool start() {
    static bool running = false;
    if (running) return true;
    pthread_t thread;
    if (pthread_create(&thread, 0, reader, 0)) return false;
    return running = true;
}

// What the bars show, 0..256 of their height, or -1 for dark. Kept by the one thread that draws.
struct Bars {
    int left, right;  // road speed, engine speed
    uint32_t drawn;
    int kph, rpm;       // the values themselves, -1: none; rpm in steps of 100
    static int follow(int shown, int value, int top) {
        if (value < 0) return -1;
        const int goal = value >= top ? 256 : value * 256 / top;
        if (shown < 0) return goal;
        const int step = (goal - shown) / 2;
        return step ? shown + step : goal;
    }
    // true: something changed and the last drawing is at least 100 ms old
    bool due(uint32_t now) {
        if (now - drawn < 100) return false;
        const int l = follow(left, shared().kph.get(now), TopKph), r = follow(right, shared().rpm.get(now), TopRpm);
        const int speed = shared().kph.get(now), raw = shared().rpm.get(now), revs = raw < 0 ? -1 : (raw + 50) / 100 * 100;
        if (l == left && r == right && speed == kph && revs == rpm) return false;
        left = l; right = r; kph = speed; rpm = revs; drawn = now;
        return true;
    }
};
}  // namespace live
