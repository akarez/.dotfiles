#!/usr/bin/env python3
# ============================================================================
# monitor-listener.py — react to Hyprland monitor hotplug events.
# Connects to Hyprland's socket2 event stream (no socat needed) and runs
# monitor-manager.sh whenever a monitor is added or removed. Lid open/close is
# handled separately via `bindl = switch:Lid Switch` in hyprland.conf.
# ============================================================================
import os
import socket
import subprocess
import threading
import time

SIG = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
XRT = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
SOCK = f"{XRT}/hypr/{SIG}/.socket2.sock"
MGR = os.path.expanduser("~/.config/hypr/scripts/monitor-manager.sh")
WATCH = ("monitoradded", "monitorremoved", "monitoraddedv2", "monitorremovedv2")

_timer = None


def run_manager():
    # debounce: a single hotplug emits several events (monitoradded + v2 ...).
    # Coalesce them into one manager run ~250ms after the last event.
    global _timer
    if _timer is not None:
        _timer.cancel()
    _timer = threading.Timer(0.25, lambda: subprocess.Popen(["bash", MGR, "apply"]))
    _timer.daemon = True
    _timer.start()


def main():
    while True:
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(SOCK)
            buf = b""
            while True:
                chunk = s.recv(4096)
                if not chunk:
                    break
                buf += chunk
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    event = line.decode("utf-8", "ignore").split(">>", 1)[0]
                    if event in WATCH:
                        run_manager()
        except (FileNotFoundError, ConnectionRefusedError, OSError):
            pass
        time.sleep(1)  # socket gone (Hyprland restart?) — retry


if __name__ == "__main__":
    main()
