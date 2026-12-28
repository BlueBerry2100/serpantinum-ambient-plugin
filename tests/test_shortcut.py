"""Exercise the shortcut editor without touching the desktop or real config."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import shortcut as sc

SUGGESTION = "SUPER + SHIFT + A"


class ShortcutTests(unittest.TestCase):
    def setUp(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.dict(os.environ, XDG_CONFIG_HOME=folder, NIRI_CONFIG=""))
        self.run_cmd = self.enterContext(patch("subprocess.run"))
        self.run_cmd.return_value.stdout = b'[{"modmask":64,"key":"A"}]'
        self.root = Path(folder)

    def put(self, rel, text):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)
        return p

    def test_roundtrip(self):
        for wm, original in {
            "sway": "bindsym $mod+F exec firefox\n",
            "hyprland": 'hl.bind("SUPER + F", hl.dsp.exec_cmd("firefox"))\n',
            "mango": "bind=SUPER,F,spawn,firefox\n",
            "niri": 'binds {\n Mod+F { spawn "firefox"; }\n}\n',
            "umbriel": '[keybinds]\n"Mod+F" = { action = "spawn firefox" }\n',
        }.items():
            with self.subTest(wm=wm):
                path = self.put(sc.FILES[wm], original)
                self.assertEqual(sc.manage(wm, "set", SUGGESTION), SUGGESTION)
                with self.assertRaisesRegex(ValueError, "conflict"):
                    sc.manage(wm, "set", "Mod4+f", SUGGESTION)
                new = sc.manage(wm, "set", "Ctrl+Super+J", SUGGESTION)
                self.assertEqual(sc.manage(wm, "read"), new)
                with self.assertRaisesRegex(ValueError, "changed"):
                    sc.manage(wm, "remove", "", SUGGESTION)
                sc.manage(wm, "remove", "", new)
                self.assertEqual(path.read_text(), original)

    def test_no_automatic_writes(self):
        original = "bindsym $mod+F exec firefox\n"
        path = self.put(sc.FILES["sway"], original)
        self.assertEqual(sc.manage("sway", "read"), "")
        with self.assertRaises(ValueError):
            sc.manage("sway", "auto")
        self.assertEqual(path.read_text(), original)
        self.assertEqual(list(path.parent.iterdir()), [path])
        self.run_cmd.assert_not_called()

    def test_occupied(self):
        for wm, original in {
            "sway": "bindsym Shift+$mod+a exec other\n",
            "niri": 'binds {\n Mod+Shift+A {\n spawn "other";\n }\n}\n',
        }.items():
            path = self.put(sc.FILES[wm], original)
            with self.assertRaisesRegex(ValueError, "conflict"):
                sc.manage(wm, "set", SUGGESTION)
            self.assertEqual(path.read_text(), original)
        self.run_cmd.assert_not_called()

    def test_legacy_and_live_conflict(self):
        self.put(sc.FILES["hyprland"], "-- keybinds.json\n")
        original = dict(version=1, binds=[dict(type="exec", keys="SUPER + SHIFT + P",
                        cmd="serpantinum plugin ipc blueberry.ambient toggle")])
        p = self.put("hypr/keybinds.json", json.dumps(original))
        self.run_cmd.return_value.stdout = b'[{"modmask":65,"key":"a"}]'
        with self.assertRaisesRegex(ValueError, "conflict"):
            sc.manage("hyprland", "set", SUGGESTION)
        self.assertEqual(p.read_text(), json.dumps(original))
        self.run_cmd.return_value.stdout = b'[{"modmask":64,"key":"a"}]'
        sc.manage("hyprland", "set", SUGGESTION)
        entry = json.loads(p.read_text())["binds"][1]
        self.assertEqual(entry["cmd"], sc.COMMAND)
        self.assertEqual(entry["group"], 1)
        sc.manage("hyprland", "remove", "", SUGGESTION)
        self.assertEqual(json.loads(p.read_text()), original)

    def test_rollback(self):
        original = "bindsym $mod+F exec firefox\n"
        p = self.put(sc.FILES["sway"], original)
        self.run_cmd.side_effect = subprocess.TimeoutExpired("swaymsg", 8)
        with self.assertRaisesRegex(ValueError, "write"):
            sc.manage("sway", "set", SUGGESTION)
        self.assertEqual(p.read_text(), original)


if __name__ == "__main__":
    unittest.main()
