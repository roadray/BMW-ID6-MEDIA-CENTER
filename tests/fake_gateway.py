# A pretended car gateway for build/selftest_live.sh: HSFZ on 127.0.0.1. usage: fake_gateway.py <mode> <port file> <request log>
import socket, struct, sys, time, threading
mode, portfile, log = sys.argv[1:4]
s = socket.socket(); s.bind(('127.0.0.1', 0)); s.listen(4)
out = open(log, 'ab', 0); began = time.time()
def pack(kind, body): return struct.pack('>IH', len(body), kind) + body
def serve(c):
    def get(n):
        b = b''
        while len(b) < n:
            d = c.recv(n - len(b))
            if not d: raise EOFError
            b += d
        return b
    turn = 0
    try:
        while True:
            n, kind = struct.unpack('>IH', get(6)); body = get(n); out.write(b'%d %s\n' % (kind, body.hex().encode()))
            if kind != 1: continue
            turn += 1; pid = body[3]; answer = b'\x12\xf4\x41' + bytes([pid])
            c.sendall(pack(2, body))  # the gateway's receipt
            if mode == 'silent' or (mode == 'stops' and time.time() - began > 1.5): continue
            if mode == 'refuse': c.sendall(pack(1, b'\x12\xf4\x7f\x01\x12')); continue
            if mode == 'garbage': c.sendall(struct.pack('>IH', 0xffffffff, 1) + b'x' * 64); continue
            if mode == 'chatty':
                c.sendall(pack(0x12, b'')); c.sendall(pack(1, b'\x18\xf4\x41\x0c\xff\xff')); c.sendall(pack(1, b'\x12\xf4\x7f\x01\x78')); c.sendall(pack(1, b'\x12\xf4\x41\x05\x99'))
            reply = pack(1, answer + (struct.pack('>H', 3500 * 4) if pid == 0x0c else bytes([125])))
            if mode == 'chatty':
                for b in reply: c.sendall(bytes([b])); time.sleep(0.002)
            else: c.sendall(reply)
            if mode == 'drops' and turn == 6: c.close(); return
    except (EOFError, OSError): pass
open(portfile, 'w').write(str(s.getsockname()[1]))
while True: threading.Thread(target=serve, args=(s.accept()[0],), daemon=True).start()
