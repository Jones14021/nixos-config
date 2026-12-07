import logging
import os
import subprocess
import sys
import time

import serial


ROTARY_WINDOW = 0.15
BUTTON_COOLDOWN = 2.5
HANDSHAKE_TIMEOUT = 8.0
BOOT_DELAY = 3.0
RETRY_DELAY = 3.0
MAX_LINE_LENGTH = 256
ACCESS_CHECK_INTERVAL = 1.0


class Controller:
    def __init__(self, wpctl, playerctl):
        self.wpctl = wpctl
        self.playerctl = playerctl
        self.rotary_total = 0
        self.rotary_deadline = None
        self.last_press = float("-inf")

    def run(self, arguments):
        try:
            subprocess.run(arguments, check=True, timeout=3)
        except (OSError, subprocess.SubprocessError) as error:
            logging.warning("Control command failed: %s", error)

    def handle(self, message, now):
        if message in ("UP", "DOWN"):
            if self.rotary_deadline is None:
                self.rotary_deadline = now + ROTARY_WINDOW
            self.rotary_total += 1 if message == "UP" else -1
        elif message == "PRESS" and now - self.last_press >= BUTTON_COOLDOWN:
            self.last_press = now
            self.run([self.playerctl, "play-pause"])

    def flush(self, now):
        if self.rotary_deadline is None or now < self.rotary_deadline:
            return
        if self.rotary_total:
            adjustment = "5%+" if self.rotary_total > 0 else "5%-"
            self.run([self.wpctl, "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", adjustment])
        self.rotary_total = 0
        self.rotary_deadline = None


def listen(device, controller):
    with serial.Serial(device, 9600, timeout=0.05, write_timeout=1, exclusive=True) as port:
        start = time.monotonic()
        deadline = start + HANDSHAKE_TIMEOUT
        next_ping = start + BOOT_DELAY
        identified = False
        buffer = bytearray()
        next_access_check = start
        while True:
            now = time.monotonic()
            if now >= next_access_check:
                if not os.access(device, os.R_OK | os.W_OK):
                    raise PermissionError("device access revoked")
                next_access_check = now + ACCESS_CHECK_INTERVAL
            if not identified:
                if now >= deadline:
                    raise TimeoutError("device did not identify itself as VOLUMEKNOB")
                if now >= next_ping:
                    port.write(b"PING\n")
                    next_ping = now + BOOT_DELAY
            data = port.read(128)
            for byte in data:
                if byte == 10:
                    message = buffer.decode("ascii", errors="replace").strip()
                    buffer.clear()
                    if not identified and message == "VOLUMEKNOB":
                        identified = True
                        logging.info("Volume knob identified")
                    elif identified:
                        controller.handle(message, time.monotonic())
                elif len(buffer) < MAX_LINE_LENGTH:
                    buffer.append(byte)
                else:
                    raise ValueError("serial message too long")
            if identified:
                controller.flush(time.monotonic())


def main():
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    device, wpctl, playerctl = sys.argv[1:]
    while True:
        if not os.access(device, os.R_OK | os.W_OK):
            time.sleep(RETRY_DELAY)
            continue
        try:
            listen(device, Controller(wpctl, playerctl))
        except (OSError, serial.SerialException, TimeoutError, ValueError) as error:
            if os.access(device, os.R_OK | os.W_OK):
                logging.warning("Volume knob unavailable: %s", error)
            time.sleep(RETRY_DELAY)


if __name__ == "__main__":
    main()
