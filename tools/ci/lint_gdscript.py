#!/usr/bin/env python3
"""Checks every script of the game with Godot's own analyser and fails on any
error or warning turned on in project.godot (debug/gdscript/warnings).

The analyser is only reachable through the editor's language server, so this
opens the project headless and asks for the diagnostics of each file. Loop
variables may stay without a type: they mostly walk over JSON.

Usage: GODOT=/path/to/godot python3 tools/ci/lint_gdscript.py [port]
"""
import json
import os
import re
import signal
import socket
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 6015
START_SECONDS = 90
REPLY_SECONDS = 20


def scripts():
    listed = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "*.gd"], cwd=ROOT, text=True)
    return [f for f in listed.split("\n") if f and not f.startswith("tests/") and os.path.exists(os.path.join(ROOT, f))]


class Server:
    def __init__(self):
        self.buffer = b""
        end = time.time() + START_SECONDS
        while True:
            try:
                self.socket = socket.create_connection(("127.0.0.1", PORT))
                break
            except OSError:
                if time.time() > end:
                    sys.exit("o servidor de linguagem do Godot não abriu")
                time.sleep(0.5)
        self.socket.settimeout(REPLY_SECONDS)

    def send(self, **message):
        body = json.dumps({"jsonrpc": "2.0", **message}).encode()
        self.socket.sendall(b"Content-Length: %d\r\n\r\n" % len(body) + body)

    def receive(self):
        while True:
            head = self.buffer.find(b"\r\n\r\n")
            if head >= 0:
                end = head + 4 + int(re.search(rb"Content-Length: (\d+)", self.buffer[:head])[1])
                if len(self.buffer) >= end:
                    message = json.loads(self.buffer[head + 4:end])
                    self.buffer = self.buffer[end:]
                    return message
            data = self.socket.recv(1 << 16)
            if not data:
                sys.exit("o Godot fechou no meio da verificação")
            self.buffer += data

    def diagnostics(self, path):
        uri = "file://" + os.path.join(ROOT, path)
        with open(os.path.join(ROOT, path), encoding="utf-8") as file:
            text = file.read()
        self.send(method="textDocument/didOpen", params={
            "textDocument": {"uri": uri, "languageId": "gdscript", "version": 1, "text": text}})
        while True:
            message = self.receive()
            if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"].endswith("/" + path):
                return message["params"]["diagnostics"]


def main():
    editor = subprocess.Popen(
        [os.environ.get("GODOT", "godot"), "--headless", "--editor", "--path", ROOT, "--lsp-port", str(PORT)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    try:
        server = Server()
        server.send(id=1, method="initialize", params={"processId": None, "rootUri": "file://" + ROOT, "capabilities": {}})
        while server.receive().get("id") != 1:
            pass
        server.send(method="initialized", params={})
        files = scripts()
        problems = 0
        for path in files:
            for found in server.diagnostics(path):
                text = found["message"].replace("\n", " ")
                if '"for" iterator' in text:
                    continue
                problems += 1
                print(f"{path}:{found['range']['start']['line'] + 1}: {text}")
        print(f"{len(files)} scripts, {problems} problemas")
    finally:
        os.killpg(editor.pid, signal.SIGKILL)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
