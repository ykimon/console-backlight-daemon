# console-backlight-daemon

Turn off a laptop's panel backlight after console idle time on a **TTY-only
Linux system** (no display server), and wake it up on **any** key press or
touchpad/trackpoint activity.

```
idle 5 min  ->  backlight off (panel powers down)
any key     ->  backlight back on instantly, console intact
```

## The problem

You run a laptop as a text console (getty on `tty1`, no X11/Wayland) — for
example as a headless dev box you SSH into. Two things go wrong:

* The login prompt stays lit **for days**, burning the panel and battery.
* The stock fix — kernel console blanking (`consoleblank=N` boot parameter,
  or `setterm --blank`) — actually powers the panel off, but then **no key
  press ever wakes it**. The machine is alive over SSH, the console is
  there, the screen stays dark until reboot.

This was observed on Intel graphics (`i915drmfb`, TigerLake eDP panel) with
kernel 7.0, and matches DPMS wake failures reported for amdgpu since
kernel 6.18:

* [amd-gfx: External monitor fails to wake up from DPMS/consoleblank since 6.18](https://lists.freedesktop.org/archives/amd-gfx/2026-January/136287.html)
* [Arch Linux forums: Console display session does not wake after screen blank](https://bbs.archlinux.org/viewtopic.php?id=311447)

An additional quirk found on i915: after an fbdev unblank the driver
**reapplies its saved power state asynchronously** for up to a couple of
seconds. Writing `bl_power=0` alone (or immediately after an unblank) gets
silently reverted, so the panel stays dark even though every sysfs value
looks correct.

## Why this daemon instead

The daemon never puts the display pipeline to sleep, so there is nothing to
"fail to wake":

* **Off:** writes `4` (`FB_BLANK_POWERDOWN`) to the backlight's `bl_power`.
  Only the backlight rail is gated; the CRTC/panel keep running.
* **On:** on any input event, restores the backlight with an ordered
  sequence that survives the i915 async behavior:
  `fb0/blank=0` → settle pause → `bl_power=0` → re-assert `brightness`.
* **Input:** watches `/dev/input/event*` with `select()` — zero CPU while
  idle. Reading evdev does not consume input for other readers, so the key
  that wakes the console also reaches the shell.
* **Self-healing:** the kernel re-registers i8042/serio input devices on
  some laptops (this looks like EOF on the evdev fd). The daemon re-scans
  and re-opens devices automatically, and also restores the backlight when
  it (re)starts — it heals a stuck dark panel left over from earlier
  experiments.

No dependencies beyond Python 3 (stdlib only).

## Requirements

* Linux with the framebuffer console (fbcon) and a backlight class device
  (`/sys/class/backlight/`) — any laptop with an internal panel.
* `python3` (3.8+), no extra packages.
* Root: installed as a system-wide systemd service.

## Install

```bash
git clone https://github.com/ykimon/console-backlight-daemon.git
cd console-backlight-daemon
sudo ./install.sh
```

The script copies the daemon to `/usr/local/sbin/`, installs the service,
and enables it. The panel backlight is restored immediately on start.

## Configuration

All knobs are `Environment=` lines in
`/etc/systemd/system/console-backlight.service`:

| Variable           | Default                        | Meaning                                              |
|--------------------|--------------------------------|------------------------------------------------------|
| `IDLE_SECONDS`     | `300`                          | Seconds of no input before the backlight turns off   |
| `RESCAN_INTERVAL`  | `5`                            | Seconds between input device re-scans                |
| `WAKE_SETTLE`      | `2`                            | Pause after fbdev unblank before reasserting state (i915 async) |
| `FB_BLANK`         | `/sys/class/graphics/fb0/blank`| fbdev blank control of the console framebuffer       |
| `INPUT_GLOB`       | `/dev/input/event*`            | Which input devices to watch                         |
| `BACKLIGHT_GLOB`   | `/sys/class/backlight/*`       | Which backlight devices to control                   |

After editing:

```bash
sudo systemctl daemon-reload && sudo systemctl restart console-backlight
```

## Verify

```bash
journalctl -u console-backlight -f
# ... idle 300s: backlight off
# ... input: backlight on
```

Current panel state:

```bash
cat /sys/class/backlight/*/bl_power   # 4 = off, 0 = on
```

## Uninstall

```bash
sudo ./uninstall.sh
```

## Tested on

* Ubuntu 26.04.1, kernel `7.0.0-44-generic`
* Lenovo ThinkPad T14 Gen 2 (TigerLake-LP Iris Xe, `i915drmfb`)
* Text console only (`tty1`, no display server)

## Limitations

* TTY consoles only. Under X11/Wayland use `xset dpms` / your desktop's
  power settings instead — they have working wake paths.
* Designed for laptops with a backlight class device; desktop monitors
  over HDMI/DP have no `/sys/class/backlight`, so DPMS is the only option
  there (and its wake path is exactly what is broken on recent kernels).

## License

[MIT](LICENSE)
