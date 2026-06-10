#!/usr/bin/env python3
"""
Simple long-running app for systemd service demo.
Handles SIGTERM gracefully, logs to file, and supports watchdog.
"""
import time
import signal
import sys
import logging
import os

# ── Logging ───────────────────────────────────────────────────────────────────
logging.basicConfig(
    filename='/var/log/myapp.log',
    level=logging.INFO,
    format='%(asctime)s %(levelname)s %(message)s'
)
logger = logging.getLogger(__name__)


# ── Signal handling ───────────────────────────────────────────────────────────
def handle_sigterm(sig, frame):
    """Graceful shutdown on SIGTERM — systemd sends this on stop/restart."""
    logger.info("SIGTERM received — shutting down cleanly")
    sys.exit(0)


def handle_sighup(sig, frame):
    """Reload config on SIGHUP — triggered by ExecReload in .service file."""
    logger.info("SIGHUP received — reloading configuration")


signal.signal(signal.SIGTERM, handle_sigterm)
signal.signal(signal.SIGHUP, handle_sighup)


# ── Watchdog ping ─────────────────────────────────────────────────────────────
def notify_watchdog():
    """Ping systemd watchdog to confirm the process is healthy."""
    try:
        import sdnotify
        n = sdnotify.SystemdNotifier()
        n.notify("WATCHDOG=1")
    except ImportError:
        pass  # sdnotify optional — watchdog still works via WatchdogSec timeout


# ── Main loop ─────────────────────────────────────────────────────────────────
logger.info(f"myapp started — PID {os.getpid()}")

cycle = 0
while True:
    cycle += 1
    logger.info(f"cycle {cycle} — app running normally")
    notify_watchdog()
    time.sleep(10)
