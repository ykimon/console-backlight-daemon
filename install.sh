#!/usr/bin/env bash
# Install console-backlight-daemon as a system service.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -ne 0 ]]; then
    echo "Please run as root: sudo ./install.sh" >&2
    exit 1
fi

install -m 0755 "$SCRIPT_DIR/console-backlight-daemon" /usr/local/sbin/console-backlight-daemon
install -m 0644 "$SCRIPT_DIR/console-backlight.service" /etc/systemd/system/console-backlight.service

systemctl daemon-reload
systemctl enable --now console-backlight.service

echo
echo "Installed and started."
echo "To change the idle timeout, edit IDLE_SECONDS in"
echo "  /etc/systemd/system/console-backlight.service"
echo "then run:  systemctl daemon-reload && systemctl restart console-backlight"
echo "Logs:      journalctl -u console-backlight -f"
