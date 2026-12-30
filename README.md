# Ambient for Serpantinum

Mix white, pink and brown noise with local recordings. Save the balance as a preset, then switch mixes from your desktop or pause them with your media keys.

[Русская инструкция](README.ru.md)

![Ambient mixer and desktop widget showing the Nightfall preset](preview.png)

The three synthesized noise loops are included. Campfire, Forest and Ocean in the preview are examples of local files. The presets and wallpaper are for the screenshot only.

## Requirements

- Serpantinum 2.8.0 or later with plugin API 1 and a Wayland session
- Python 3 with NumPy and PyGObject providing Gio and GLib
- A session D-Bus and a PulseAudio-compatible server such as PipeWire with pipewire-pulse
- The pacat and pactl utilities, and FFmpeg
- Optional libsndfile with Opus support for lower memory use, playerctl for media commands and a file manager for the folder button

On Arch Linux the relevant packages are `python`, `python-numpy`, `python-gobject`, `libpulse`, `ffmpeg` and optionally `libsndfile` and `playerctl`. Ambient does not install dependencies.

## Install from a local checkout

Run these commands from the repository root. Leave the folder in place while it is linked. Allow the **Run commands** permission after reviewing the code. Enable Ambient under Settings → Plugins.

```sh
serpantinum plugin validate .
serpantinum plugin link .
serpantinum plugin enable blueberry.ambient
```

Add **Ambient** in the bar settings and in the desktop widget editor. Click the wave icon to open the mixer. Middle-click toggles playback and scrolling over the icon adjusts master volume. Click × or press Esc while the mixer has focus to close it without stopping playback.

## Optional sound library

Click the download arrow beside the keyboard in the mixer. The bundled catalog works offline. Download a track, click the size beside a group, or use **Download all**. The four synthesized loops in [Water and Wind](https://github.com/BlueBerry2100/serpantinum-ambient-sounds/releases/tag/v1.0.0) take about 4.6 MiB together. The refresh button checks for new releases. You can cancel a transfer and keep completed files.

Only refresh and download use **network**. The local Python helper requires **exec**. Requests go to GitHub, its raw content host and release asset servers. GitHub receives the requested URL and standard connection metadata. No file list or presets are sent. Playback needs no connection. Files are checked against the catalog size and SHA-256 before installation. The catalog and download records live in hidden JSON files inside the library. Press the trash button twice to remove a download. Ambient skips conflicting personal files and protects edited downloads.

## Sound groups

Click **+** beside the tabs, enter a group name and click **Save**. Ambient uses `mkdir` to create a folder. **Sound folder** opens the selected group. Select **All** to open the library root and manage groups with a file manager. Each direct subfolder is a group. Deeper folders are ignored.

Switching tabs keeps the mix playing. Presets and the widget span all groups. The built-in loops appear last in **All** and on the **Noise** tab.

Moving a uniquely named recording from the library root into a group updates existing presets. Presets use relative paths. After renaming a file or group or moving files between groups, select the affected sounds again and update the preset.

## Mix and save

1. Select a landscape to start its sound. Click it again to remove the channel. Drag the sliders to set the balance.
2. Use **Sound folder** to add files directly to the library. MP3, WAV, FLAC, OGG, Opus, AAC and M4A are supported when the decoder is available. The list refreshes automatically.
3. Enter a name and press **Save**. Reusing the name updates that preset. Keep filenames stable so presets can find their channels.
4. The widget shows selected sounds even while paused. Use the arrows or click the preset name for a list. An asterisk marks unsaved changes.

All files loop. Use recordings with matching ends for smooth transitions. No automatic crossfade is applied to imported files.

## Keyboard shortcuts

Ambient leaves shortcuts unchanged when enabled. To bind the mixer, click the keyboard beside **Sound folder**. If no shortcut exists, the editor suggests Super + Shift + A. Keep it or type another combination and click **Save**. Ambient checks for conflicts before saving. The trash button removes the binding. Playback uses the normal media keys.

You can also find Ambient in Keyboard Shortcuts. Both editors use the same file. Reopen the editor after external changes. Remove the binding before uninstalling Ambient.

Shortcut editing requires Python 3.11+ and the standard writable Serpantinum split configuration for Hyprland (Lua or the legacy JSON loader), Niri, Sway, Mango or Umbriel. The parser is adapted from [Keyboard Shortcuts 2.2.2](https://github.com/BlueBerry2100/serpantinum-keybinds-plugin). Only the managed file is checked, plus active Hyprland bindings via hyprctl. Custom includes and layout-specific aliases may escape detection. A .ambient.bak copy is saved next to the file before changes. Hyprland, Sway and Mango reload through hyprctl, swaymsg or mmsg. Niri runs validation. If shortcut editing is unavailable, the panel and widget still work. You can also bind these commands manually.

| Action | Command |
| --- | --- |
| Open or close the mixer | `serpantinum plugin window blueberry.ambient mixer toggle` |
| Play or pause Ambient | `serpantinum plugin ipc blueberry.ambient toggle` |
| Check the current state | `serpantinum plugin ipc blueberry.ambient status` |
| Stop and release decoders after first playback | `playerctl -p ambient stop` |

After first playback, the player is available over MPRIS as Ambient. All channels share a single output. When available, the Serpantinum EQ sink is selected on playback. Pause and resume to reselect the sink.

## Permissions and privacy

**compositor** identifies the session. **exec** runs the shortcut helper, compositor tools and player. Quickshell starts the bundled Python player when playback is requested. The player runs pactl to list sinks, pacat to send PCM audio and FFmpeg for files outside the native decoder path. It reads local file URLs only. Local use requires no account, internet connection or background service.

The default library directory is `~/.local/share/serpantinum/plugin-data/blueberry.ambient/`. The plugin stores mix settings and presets through the Serpantinum settings API. Local MPRIS clients can see the selected sound names, which may include filenames. Disable Ambient to end the player. To disconnect a local checkout, run `serpantinum plugin unlink blueberry.ambient`. Avoid purging plugin data if you want to keep your library.

## Verification and license

Run `python3 -B -m unittest discover -s tests` for offline catalog and shortcut tests. Run `python3 -B tests/check.py` from the repository root to verify the translation catalogs and included loops without playing audio. The project is distributed under [AGPL-3.0-or-later](LICENSE). The bundled noise files were generated with the FFmpeg anoisesrc filter. No third-party field recordings are distributed.
