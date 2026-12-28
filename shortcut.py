"""Manage only the Ambient mixer action in Serpantinum's shared shortcut file."""
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

from bindings import Config, FILES, RELOAD, check, combo, render_key, write

COMMAND = "serpantinum plugin window blueberry.ambient mixer toggle"
DEFAULT = "SUPER + SHIFT + A"


def location(wm):
    root = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    path = root / FILES[wm]
    if wm == "sway" and not path.exists() and not path.is_symlink():
        path = root / "sway/configDir/keybinds"
    if wm == "niri" and os.getenv("NIRI_CONFIG"):
        check(Path(os.environ["NIRI_CONFIG"]).resolve() == (root/"niri/config.kdl").resolve())
    check(not path.is_symlink() and path.is_file(), "missing")
    if wm == "hyprland" and "keybinds.json" in path.read_text():
        path = root / "hypr/keybinds.json"
        check(not path.is_symlink() and path.is_file(), "missing")
    return path


def check_live(keys):
    # Hyprland may have additional binds from other Lua files or runtime IPC.
    out = subprocess.run(["hyprctl", "-j", "binds"], capture_output=True, timeout=3, check=True)
    mods = {"SUPER": 64, "SHIFT": 1, "CTRL": 4, "ALT": 8}
    *parts, key = keys.split(" + ")
    mask = sum(mods[m] for m in parts)
    live = json.loads(out.stdout)
    check(isinstance(live, list) and live)
    for bind in live:
        if bind["modmask"] == mask:
            check(bind["key"].upper() != key.upper() and not bind.get("catch_all"), "conflict")
            # A physical keycode cannot safely be compared to a layout-dependent name.
            check(not bind.get("keycode"), "format")


def apply(wm, path, original, updated):
    mode = stat.S_IMODE(path.stat().st_mode)
    check(path.read_bytes() == original.encode() and not path.is_symlink(), "changed")
    write(path.with_name(path.name + ".ambient.bak"), original)
    check(path.read_bytes() == original.encode() and not path.is_symlink(), "changed")
    write(path, updated, mode)
    try:
        if wm in RELOAD or wm == "niri":
            subprocess.run(RELOAD.get(wm, ["niri", "validate"]), capture_output=True,
                           check=True, timeout=8)
    except (OSError, subprocess.SubprocessError):
        if not path.is_symlink() and path.read_bytes() == updated.encode():
            write(path, original, mode)
        raise ValueError("write")


def manage(wm, action, requested="", expected=""):
    path = location(wm)
    original = path.read_bytes().decode()
    legacy = path.suffix == ".json"
    if legacy:
        data = json.loads(original)
        check(data["version"] == 1 and isinstance(data["binds"], list))
        items = data["binds"]
    else:
        cfg = Config(wm, original)
        items = cfg.items
        if action != "read":
            # Never assume that unparsed bindings are available.
            parsed = {row for span in cfg.spans for row in span}
            prefixes = {"sway": ("bindsym", "bindcode"), "mango": ("bind",),
                        "umbriel": ('"', "'"), "hyprland": ("hl.bind(",)}
            for row, line in enumerate(cfg.lines):
                if row in parsed or not line.strip().startswith(prefixes.get(wm, ())):
                    continue
                if wm == "hyprland" and "mouse:" in line:
                    continue
                raise ValueError("format")
    matches = [i for i, b in enumerate(items) if b.get("type") == "exec"
               and " ".join(b.get("cmd", "").split()) == COMMAND]
    check(len(matches) <= 1, "conflict")
    index = matches[0] if matches else -2
    current = items[index]["keys"] if matches else ""
    if action == "read" or (action == "auto" and current):
        return current
    check(action in ("auto", "set", "remove"))
    check(current == expected, "changed")
    keys = ""
    item = None
    if action != "remove":
        keys = combo(DEFAULT if action == "auto" else requested)
        check(" + " in keys and keys.split(" + ")[-1].upper() not in
              ("MOD", "MOD4", "MOD1", "META", "WIN", "CONTROL"), "invalid")
        render_key(wm, keys)
        if current and combo(current).upper() == keys.upper():
            return current
        for i, b in enumerate(items):
            if i == index:
                continue
            group = b["type"].startswith("workspace_")
            occupied = b["keys"] + (" + 1" if group else "")
            name = combo(occupied).upper()
            if group:
                check(keys.upper() not in [name[:-1] + str(n) for n in range(10)], "conflict")
            else:
                check(keys.upper() != name, "conflict")
        if wm == "hyprland":
            check_live(keys)
        item = dict(items[index]) if matches else dict(name="Ambient", type="exec",
            cmd=COMMAND, group="Панели оболочки" if legacy else 1)
        item["keys"] = keys
    elif not current:
        return ""
    if legacy:
        if not item:
            items.pop(index)
        elif matches:
            items[index] = item
        else:
            items.append(item)
        updated = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    else:
        updated = cfg.change(index, item).text
    apply(wm, path, original, updated)
    return keys


if __name__ == "__main__":
    try:
        result = {"keys": manage(*sys.argv[1:])}
    except (ValueError, KeyError, TypeError, IndexError, AttributeError) as exc:
        msg = str(exc)
        result = {"error": msg if msg in ("missing", "changed", "conflict", "invalid", "write") else "format"}
    except (OSError, subprocess.SubprocessError):
        result = {"error": "write"}
    print(json.dumps(result))
