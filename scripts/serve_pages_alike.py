#!/usr/bin/env python3
"""Serve dist/site with GitHub Pages-like headers and behavior."""

from __future__ import annotations

import argparse
import functools
import http.server
import mimetypes
import os
from pathlib import Path
from typing import BinaryIO


PAGES_MIME_TYPES = {
    ".wasm": "application/wasm",
    ".json": "application/json",
    ".js": "text/javascript",
    ".html": "text/html; charset=utf-8",
    ".css": "text/css",
    ".svg": "image/svg+xml",
    ".sha256": "text/plain",
    ".gz": "application/gzip",
    ".tgz": "application/gzip",
    ".tar": "application/octet-stream",
}


class PagesAlikeHandler(http.server.SimpleHTTPRequestHandler):
    """SimpleHTTPRequestHandler with GitHub Pages-like local QA behavior."""

    server_version = "PagesAlikeHTTP/0.1"

    def __init__(self, *args, directory: str, **kwargs):
        self.site_root = Path(directory).resolve()
        self.not_found_path = self.site_root / "404.html"
        super().__init__(*args, directory=directory, **kwargs)

    def end_headers(self) -> None:
        self.send_header("access-control-allow-origin", "*")
        super().end_headers()

    def guess_type(self, path: str) -> str:
        suffixes = Path(path).suffixes
        if suffixes[-2:] == [".tar", ".gz"]:
            return "application/gzip"
        mime_type = PAGES_MIME_TYPES.get(Path(path).suffix.lower())
        if mime_type is not None:
            return mime_type
        return mimetypes.guess_type(path)[0] or "application/octet-stream"

    def list_directory(self, path: str) -> BinaryIO | None:
        self.send_pages_404()
        return None

    def send_error(self, code: int, message: str | None = None, explain: str | None = None) -> None:
        if code == 404:
            self.send_pages_404()
            return
        super().send_error(code, message, explain)

    def send_pages_404(self) -> None:
        body = self._not_found_body()
        self.send_response(404, "Not Found")
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _not_found_body(self) -> bytes:
        if self.not_found_path.is_file():
            return self.not_found_path.read_bytes()
        return b"<!doctype html><title>404 Not Found</title><h1>404 Not Found</h1>"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Serve a static site like GitHub Pages")
    parser.add_argument("root", help="static site root, usually dist/site")
    parser.add_argument("port", nargs="?", type=int, default=8000, help="port to listen on (default: 8000)")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    root = Path(args.root).resolve()
    if not root.is_dir():
        raise SystemExit(f"missing site root: {root}")

    handler = functools.partial(PagesAlikeHandler, directory=os.fspath(root))
    with http.server.ThreadingHTTPServer(("", args.port), handler) as httpd:
        print(f"Serving {root} at http://localhost:{args.port}/")
        httpd.serve_forever()


if __name__ == "__main__":
    main()
