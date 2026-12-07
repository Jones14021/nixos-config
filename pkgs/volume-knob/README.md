# Volume knob

The package and user service are enabled for all users on nixoldie only. The
udev rule grants access to the active local seat user and matches the CH340
adapter by USB vendor, product, interface and physical USB port; the
service additionally requires the firmware's `PING` / `VOLUMEKNOB` handshake
before accepting commands. The adapter has no unique USB serial number, so
moving it to a different port requires updating `ID_PATH` in the host's
`configuration.nix`.
Inspect the new path with `udevadm info --query=property --name=/dev/ttyUSB0`.

The knob adjusts the default PipeWire output in 5% steps. Direction messages
are combined over 150 ms to suppress bouncing; opposite messages cancel.
Press toggles media playback through MPRIS with a 2.5-second cooldown. NEXT and
PREV messages are ignored. These settings are constants in `volume-knob.py`.

After rebuilding, inspect the service with `systemctl --user status volume-knob`
and `journalctl --user -u volume-knob -f`. Replug the device if the new udev
rule has not yet been applied.
