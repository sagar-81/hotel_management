#!/usr/bin/env python3
"""
SPA-aware static server for Flutter Web (build/web).
Falls back to index.html for clean deep-link routes like /qr/<token>
instead of returning 404, and disables caching on bootstrap/entry files.
"""

import http.server
import os
import sys
from urllib.parse import unquote

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
WEB_DIR = os.path.abspath(
    sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "build", "web")
)

NO_CACHE_FILES = {
    "/",
    "/index.html",
    "/flutter_bootstrap.js",
    "/flutter_service_worker.js",
    "/main.dart.js",
    "/version.json",
}


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)

    def setup(self):
        super().setup()
        self.request.settimeout(15)

    def log_message(self, format, *args):
        try:
            super().log_message(format, *args)
        except Exception:
            pass

    def handle_one_request(self):
        try:
            super().handle_one_request()
        except (BrokenPipeError, ConnectionResetError, TimeoutError, OSError):
            self.close_connection = True

    def end_headers(self):
        path = self.path.split("?", 1)[0]
        if path in NO_CACHE_FILES:
            self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
            self.send_header("Pragma", "no-cache")
            self.send_header("Expires", "0")
        super().end_headers()

    def send_head(self):
        clean_path = unquote(self.path.split("?", 1)[0])
        rel_path = clean_path.lstrip("/")
        fs_path = os.path.realpath(os.path.join(WEB_DIR, rel_path))

        # Prevent directory traversal outside WEB_DIR
        if not fs_path.startswith(WEB_DIR):
            self.send_error(403, "Forbidden")
            return None

        # Serve index.html for any missing non-asset path (SPA fallback for /qr/..., /customer/...)
        if not os.path.exists(fs_path) or (os.path.isdir(fs_path) and not os.path.exists(os.path.join(fs_path, "index.html"))):
            self.path = "/index.html"

        return super().send_head()


class ThreadingTcpServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True
    request_queue_size = 128


if __name__ == "__main__":
    if not os.path.isdir(WEB_DIR):
        print(f"Error: Web build directory not found: {WEB_DIR}", file=sys.stderr)
        sys.exit(1)

    with ThreadingTcpServer(("0.0.0.0", PORT), SpaHandler) as httpd:
        print(f"HotelFlow Web SPA server running at http://0.0.0.0:{PORT} (dir: {WEB_DIR})", flush=True)
        httpd.serve_forever()
