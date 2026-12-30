"""A meeting point for tests/net_play.sh with ONLINE=1, on this computer alone: a notice
board that speaks as much of ntfy as the game uses, and a STUN server.
usage: net_meet.py HTTP_PORT STUN_PORT"""

import http.server
import json
import socket
import struct
import sys
import threading

COOKIE = 0x2112A442
notes = {}
news = threading.Condition()


class Board(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_POST(self):
        text = self.rfile.read(int(self.headers["Content-Length"])).decode()
        with news:
            kept = notes.setdefault(self.path.strip("/"), [])
            kept.append({"id": str(len(kept)), "event": "message", "message": text})
            news.notify_all()
        self.send_response(200)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        topic = self.path.strip("/").split("/")[0]
        self.send_response(200)
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        self.say({"id": "x", "event": "open"})
        told = 0
        while True:
            with news:
                news.wait_for(lambda: len(notes.get(topic, [])) > told)
                fresh = notes[topic][told:]
            for note in fresh:
                self.say(note)
            told += len(fresh)

    def say(self, what):
        line = json.dumps(what).encode() + b"\n"
        self.wfile.write(b"%x\r\n%s\r\n" % (len(line), line))
        self.wfile.flush()

    def log_message(self, *_):
        pass


def stun(port):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("127.0.0.1", port))
    while True:
        asked, (ip, from_port) = s.recvfrom(2000)
        if len(asked) < 20 or asked[:2] != b"\0\1":
            continue
        seen = struct.unpack(">I", socket.inet_aton(ip))[0] ^ COOKIE
        told = struct.pack(">HHBBHI", 0x20, 8, 0, 1, from_port ^ (COOKIE >> 16), seen)
        s.sendto(b"\1\1" + struct.pack(">H", len(told)) + asked[4:20] + told, (ip, from_port))


threading.Thread(target=stun, args=(int(sys.argv[2]),), daemon=True).start()
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Board).serve_forever()
