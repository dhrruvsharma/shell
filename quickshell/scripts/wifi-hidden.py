#!/usr/bin/env python3
"""Join a Wi-Fi network that doesn't broadcast its name.

    wifi-hidden.py SSID [PASSWORD]

`nmcli device wifi connect … hidden yes` asks for a scan by name but doesn't
wait for the answer, so on its own it fails until the network happens to have
been heard. This calls the name until it answers, then joins; nmcli works out
the security from what answered and marks the profile hidden, so it's found
again by itself. A profile made by an attempt that failed is taken away again
(a hidden network has no row in the panel to forget it from).

Exits with nmcli's status; what went wrong is on stderr, in English.
"""
import os
import subprocess
import sys
import time

PATIENCE = 15  # seconds to wait for the network to answer


def nmcli(*args):
    return subprocess.run(["nmcli", *args], capture_output=True, text=True, errors="replace",
                          env={**os.environ, "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8"})


def heard(ssid):
    out = nmcli("-e", "no", "-g", "SSID", "device", "wifi", "list", "--rescan", "no").stdout
    return ssid in out.split("\n")


def profiles(ssid):
    """The UUIDs of the Wi-Fi profiles for `ssid`."""
    found = set()
    for line in nmcli("-g", "UUID,TYPE", "connection", "show").stdout.splitlines():
        uuid, _, kind = line.partition(":")
        if kind != "802-11-wireless":
            continue
        name = nmcli("-e", "no", "-g", "802-11-wireless.ssid", "connection", "show", uuid).stdout
        if name.rstrip("\n") == ssid:
            found.add(uuid)
    return found


def wait_for(ssid):
    end = time.monotonic() + PATIENCE
    called = 0.0
    while not heard(ssid):
        now = time.monotonic()
        if now >= end:
            return False
        # (refused while another scan runs: asked again a little later)
        if now - called >= 4:
            nmcli("device", "wifi", "rescan", "ssid", ssid)
            called = now
        time.sleep(0.5)
    return True


def main():
    if len(sys.argv) < 2 or not sys.argv[1]:
        sys.exit("Error: no name given")
    ssid = sys.argv[1]
    password = sys.argv[2] if len(sys.argv) > 2 else ""

    if not wait_for(ssid):
        print("Error: no network with SSID found", file=sys.stderr)
        return 10

    before = profiles(ssid)
    command = ["device", "wifi", "connect", ssid]
    if password:
        command += ["password", password]
    done = nmcli(*command, "hidden", "yes")
    if done.returncode != 0:
        sys.stderr.write(done.stderr or done.stdout)
        for uuid in profiles(ssid) - before:
            nmcli("connection", "delete", uuid)
    return done.returncode


if __name__ == "__main__":
    sys.exit(main())
