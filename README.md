# Huge Red Dot REC for OBS

OBS Lua script that shows a huge red dot with `REC` text on every detected
monitor while OBS is recording or streaming.

The indicator is a real desktop overlay, not an OBS scene/source overlay. It
will not appear in normal OBS window/game captures, but full-display capture can
include it because the overlay is genuinely visible on the desktop.

## Preview

![Huge Red Dot REC overlay preview](docs/screenshots/overlay-preview.png)

![OBS Scripts settings preview](docs/screenshots/settings-preview.png)

## Requirements

- OBS Studio with Lua scripting enabled
- Linux/X11 session
- LuaJIT FFI, which is what OBS's Lua scripting runtime normally uses
- Runtime libraries: X11, XRandR, XFixes, and Cairo

On Debian, Ubuntu, or Pop!_OS, install the expected packages with:

```sh
make install-deps
```

This runs `sudo apt-get update` and installs `obs-studio`, `luajit`, `libx11-6`,
`libxrandr2`, `libxfixes3`, and `libcairo2`. Skip it if those are already
installed or if you use OBS from Flatpak, Snap, or another package source; in
that case, install the equivalent runtime libraries for your system. The
standalone `luajit` package is used by `make check`; OBS uses its own Lua
runtime when loading the script.

Wayland, macOS, and Windows are not supported by this Lua-only implementation.
Standard OBS Lua can observe recording/streaming state, but it cannot create
native transparent click-through desktop windows on those platforms without a
native helper/plugin.

## Makefile workflow

Run the local checks:

```sh
make check
```

Install the script into the default OBS scripts directory:

```sh
make install
```

Installation note: `make install` copies `huge_red_dot.lua` to
`~/.config/obs-studio/scripts/`. OBS does not always auto-enable newly copied
scripts, so open `Tools` -> `Scripts`, press `+`, and select the installed file
once. You can print the exact path with:

```sh
make print-install-path
```

Remove it again:

```sh
make uninstall
```

Set `OBS_SCRIPTS_DIR` if your OBS profile uses a different scripts directory.

## Manual install

1. Open OBS.
2. Go to `Tools` -> `Scripts`.
3. Press `+`.
4. Select `huge_red_dot.lua` from this repository.
5. Keep `Enabled`, `Show while recording`, and `Show while streaming` checked.

The overlay appears automatically when recording or streaming starts and
disappears when both are stopped.

## Settings

- `Corner`: where to place the indicator on each monitor.
- `Margin`: distance from the selected monitor corner.
- `Dot size`: diameter of the red dot.
- `Dot/text gap`: distance between the dot and the `REC` text.
- `Text`: label shown after the red dot.
- `Opacity`: overlay opacity.
