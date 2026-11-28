#!/usr/bin/env bash
# Remove console-backlight-daemon and its service.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Please run as root: sudo ./uninstall.sh" >&2
    exit 1
fi

systemctl disable --now console-backlight.service 2>/dev/null || true
rm -f /etc/systemd/system/console-backlight.service
rm -f /usr/local/sbin/console-backlight-daemon
systemctl daemon-reload

# Make sure the panel is usable after removal.
for f in /sys/class/backlight/*/bl_power; do
    echo 0 > "$f" 2>/dev/null || true
done

echo "Removed. Backlight control is back to stock behavior."
