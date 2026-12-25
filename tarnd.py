#!/usr/bin/env python3
import http.server, json, os, socketserver, subprocess
ROOT = "/usr/local/tmp/tarn/pwa"
TOKEN = open(os.path.join(ROOT, ".token")).read().strip()
PORT = 8777
def launch_tarn():
    subprocess.Popen(["/usr/local/tmp/launch-tarn.sh"],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     start_new_session=True)
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _send(self, code, body, ctype):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)
    def do_GET(self):
        p = self.path
        if p == "/launch/" + TOKEN:
            launch_tarn()
            self._send(200, LAUNCH_PAGE.encode(), "text/html")
        elif p == "/":
            self._send(200, INDEX_HTML.encode(), "text/html")
        elif p == "/manifest.webmanifest":
            self._send(200, json.dumps(MANIFEST).encode(), "application/manifest+json")
        elif p == "/sw.js":
            self._send(200, SW_JS.encode(), "text/javascript")
        elif p == "/icon-256.png":
            with open("/usr/local/tmp/tarn/pwa/icon-256.png", "rb") as f:
                self._send(200, f.read(), "image/png")
        elif p == "/status":
            self._send(200, b'{"ok":true,"app":"tarnd"}', "application/json")
        else:
            self._send(404, b"not found", "text/plain")
MANIFEST = {"name": "Tarn", "short_name": "Tarn", "start_url": "/", "scope": "/",
            "display": "standalone", "background_color": "#101418",
            "theme_color": "#101418",
            "icons": [{"src": "/icon-256.png", "sizes": "256x256", "type": "image/png"}]}
SW_JS = """
self.addEventListener('install', e => self.skipWaiting());
self.addEventListener('fetch', e => {
  e.respondWith(fetch(e.request).catch(() =>
    new Response('<!doctype html><title>Tarn</title><body style="background:#101418;color:#e8eaed;font:16px system-ui;display:grid;place-items:center;height:100vh;margin:0"><div>Launcher daemon is down.<br>Run once: <code>/usr/local/tmp/launch-tarn.sh</code></div></body>', {headers: {'Content-Type': 'text/html'}})));
});
"""
LAUNCH_PAGE = """<!doctype html>
<html><head><title>Tarn</title><link rel="icon" href="/icon-256.png">
<style>body{background:#101418;color:#e8eaed;font:16px system-ui;display:grid;place-items:center;height:100vh;margin:0}
.card{text-align:center}img{width:96px;border-radius:20px}
.note{opacity:.6;font-size:13px;display:none;margin-top:14px}</style></head>
<body><div class="card"><img src="/icon-256.png"><h2 style="font-weight:500">Tarn is opening...</h2>
<p class="note" id="note">this window can be closed</p></div>
<script>
setTimeout(function(){ window.close(); }, 900);
setTimeout(function(){ document.getElementById("note").style.display = "block"; }, 2000);
</script></body></html>"""
INDEX_HTML = """<!doctype html>
<html><head><title>Tarn</title><link rel="manifest" href="/manifest.webmanifest">
<link rel="icon" href="/icon-256.png">
<style>body{background:#101418;color:#e8eaed;font:16px system-ui;display:grid;place-items:center;height:100vh;margin:0}
.card{text-align:center}img{width:110px;border-radius:22px}
button{background:#2563eb;color:#fff;border:0;border-radius:12px;padding:14px 40px;font-size:18px;cursor:pointer}
button:hover{background:#1d4ed8}.hint{opacity:.55;font-size:13px;margin-top:18px}</style></head>
<body><div class="card"><img src="/icon-256.png"><h1 style="font-weight:500">Tarn</h1>
<button onclick="location='/launch/__TOKEN__'">Launch Tarn</button>
<p class="hint">Install this page as an app (install icon in the address bar)<br>
to get Tarn in the ChromeOS launcher.</p></div>
<script>
if (matchMedia('(display-mode: standalone)').matches) location='/launch/__TOKEN__';
</script></body></html>""".replace("__TOKEN__", TOKEN)
class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True
if __name__ == "__main__":
    with Server(("127.0.0.1", PORT), Handler) as srv:
        srv.serve_forever()
