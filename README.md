# Snowfall Screensaver

A native snowfall screensaver for [Omarchy](https://omarchy.org): one
full-screen layer-shell overlay per display, drawn with Qt Quick particles
inside the running `omarchy-shell` process.

![Snowfall over the Omarchy desktop](preview.png)

## Features

- Snow on every monitor, on the Overlay layer, with the pointer hidden and the
  keyboard grabbed.
- Four snowflake shapes — stellar dendrite, fern dendrite, sectored plate, and
  needle star — each with its own emitter, fall speed, size, and spin.
- Occasional gusts that bend the snow consistently across all displays.
- Flakes carried past a side edge are recycled just outside the opposite edge,
  so the upwind side never develops an empty patch.
- Any key, click, scroll, or a real pointer movement dismisses it.
- Follows the Omarchy idle cycle, so input the overlay never sees (media keys, a
  touchscreen), an app inhibitor, or a screen lock ends it too.
- Falls back to the built-in Omarchy screensaver when the plugin is disabled or
  the shell cannot summon it.
- Theme-aware gradient and flake color, with an optional background image.

## Requirements

- Omarchy 4.6 or newer (tested on 4.6.1), including `omarchy-shell`.
- `jq`, which the launcher wrapper uses to read `omarchy-shell idle status`.
- `python3` only for the installer's menu edit.

The plugin itself needs nothing beyond Omarchy. `rsvg-convert` and ImageMagick
are needed only to regenerate the flake textures.

## Install

```bash
omarchy plugin add https://github.com/Pillowbee/omarchy-snow-screensaver.git --enable
~/.config/omarchy/plugins/io.github.pillowbee.snowfall/install
```

The second command installs the small pieces that live outside a plugin folder:

- `~/.local/bin/omarchy-launch-screensaver` — a wrapper that summons the
  overlay. It comes before the packaged launcher in `PATH`, so both the idle
  service and **System → Screensaver** reach it.
- `~/.local/bin/omarchy-snowfall-background` — the background image picker.
- Three rows under **Appearance → Snowfall Background** in the Omarchy menu.

Anything already at those paths that Snowfall does not own is backed up to
`~/.local/state/omarchy-snow-screensaver/backup` first. A file counts as
Snowfall's only when its first lines carry one of Snowfall's exact marker
lines; mentioning Snowfall elsewhere in a custom launcher is not enough. The
installer runs entirely as your user and requires no administrator privileges.
Every file it writes is staged in a temporary file and renamed into place, so
an interrupted run cannot leave a launcher or the menu half written.

Enable or disable the plugin at any time with:

```bash
omarchy plugin enable  io.github.pillowbee.snowfall
omarchy plugin disable io.github.pillowbee.snowfall
```

A disabled plugin makes the wrapper run the built-in screensaver instead.

## Usage

The screensaver starts from the usual Omarchy idle timeout
(`shell.json → idle.screensaver`). To show it immediately:

```bash
omarchy-launch-screensaver force
```

`omarchy-launch-screensaver` with no arguments stays until input when run
outside an idle cycle, and follows the cycle when the idle service starts it.
`omarchy-launch-screensaver --builtin` runs the packaged screensaver.

## Background image

Pick one with **Appearance → Snowfall Background → Choose Image**, or:

```bash
omarchy-snowfall-background                 # file chooser
omarchy-snowfall-background --set ~/pics/x.jpg
omarchy-snowfall-background --reset         # back to the theme gradient
```

The path is stored in `~/.config/omarchy/snowfall-background` and watched live.
A chosen image is cropped to fill each display under a 38% black scrim so the
snow stays readable. If the image's aspect ratio matches the bounding box of all
displays, it is drawn once across the desktop — a 3840x1080 image spans two
1920x1080 monitors seamlessly — instead of repeating on every screen.

## Tuning

Each `SnowflakeGroup` in `Snowfall.qml` sets its own `emitRate`, `burstCount`,
`flakeSize`, `fallSpeed`, `spinSpeed`, and `flakeSource`. The shared `lifeSpan`
and the 160 px above-screen birth band live in `SnowflakeGroup.qml`. Gust timing
and strength are in `resetWind`, `startGust`, and the `gustAnimation` ramps; the
`Affector` then eases every particle's horizontal velocity toward the shared
wind value. The scrim opacity is the `Rectangle` above the `Image` in
`Snowfall.qml` (0.38).

## How it works

`Snowfall.qml` is an `overlay` plugin: a `Variants` over `Quickshell.screens`
creates one `PanelWindow` per display on `WlrLayer.Overlay`. The shell summons
it with `{"idle": true}` on the idle path or `{"idle": false}` for a manual run.
On the idle path the plugin polls `omarchy-shell idle status` every two seconds
and closes when the cycle ends, which also covers inhibitors and locking.

The wrapper in `~/.local/bin` is the only integration point outside the plugin
folder. It asks `omarchy-shell idle status` whether the idle service is in a
screensaver cycle and picks the payload accordingly. This is why a manual
launch stays up instead of disappearing on the next poll.

## Uninstall

```bash
~/.config/omarchy/plugins/io.github.pillowbee.snowfall/uninstall   # extras
omarchy plugin remove io.github.pillowbee.snowfall --yes           # the plugin
```

The uninstall script removes the wrapper, the picker, and the menu rows,
restores any file the installer backed up, and disables the plugin. Add
`--purge` to delete the chosen background path and the state directory too.

## Development

```bash
omarchy plugin validate ~/.config/omarchy/plugins/io.github.pillowbee.snowfall

# qmllint resolves the qs.* modules through a directory alias.
lint_root="${TMPDIR:-/tmp}/omarchy-qml"
mkdir -p "$lint_root" && ln -sfn "$OMARCHY_PATH/shell" "$lint_root/qs"
/usr/lib/qt6/bin/qmllint -I "$lint_root" ./*.qml

python3 tools/generate-flakes.py    # rsvg-convert + ImageMagick
```

The flake textures are generated from the script in `tools/`; the generated PNGs
are committed, so a normal install does not need the graphics tools. Keep the
runtime background path outside the repository: the plugin folder is a git
checkout and `omarchy plugin update` pulls into it.

## License

MIT. See [LICENSE](LICENSE).
