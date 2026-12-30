"""Offline checks for the GitHub sound catalog. All writes stay in temporary folders."""
import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import catalog


class CatalogTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.lib = catalog.Library(self.root)
        self.row = self.lib.data["sounds"][0]
        self.path = self.lib.path(self.row)
        self.ids = [self.row["id"]]
        self.data = (Path(catalog.__file__).parent / "noise/white.opus").read_bytes()
        self.row.update(size=len(self.data), sha256=hashlib.sha256(self.data).hexdigest())
        self.fetch = self.enterContext(patch.object(catalog, "fetch", side_effect=lambda url: io.BytesIO(self.data)))
        self.emit = self.enterContext(patch.object(catalog, "emit"))

    def test_explicit_download_progress_remove(self):
        self.lib.run("list", [])
        self.fetch.assert_not_called()
        self.lib.run("install", self.ids)
        self.assertEqual(self.lib.status(self.row), "installed")
        self.assertEqual(self.emit.call_args.kwargs["done"], len(self.data))
        self.assertEqual(self.path.read_bytes(), self.data)
        self.lib.run("remove", self.ids)
        self.assertFalse(self.path.exists())
        self.fetch.assert_called_once()

    def test_existing_personal_file(self):
        self.path.parent.mkdir()
        self.path.write_bytes(b"personal")
        for action in ("install", "remove"):
            with self.assertRaises(ValueError):
                self.lib.run(action, self.ids)
        self.assertEqual(self.path.read_bytes(), b"personal")
        self.fetch.assert_not_called()

    def test_local_edit_even_same_size(self):
        self.lib.run("install", self.ids)
        self.path.write_bytes(b"x"*len(self.data))
        with self.assertRaises(ValueError):
            self.lib.run("remove", self.ids)
        self.assertTrue(self.path.exists())

    def test_update_retains_old_file_on_bad_hash(self):
        self.lib.run("install", self.ids)
        self.row["sha256"] = "0"*64
        self.assertEqual(self.lib.status(self.row), "update")
        with self.assertRaises(ValueError):
            self.lib.run("install", self.ids)
        self.assertEqual(self.path.read_bytes(), self.data)

    def test_cancel_and_truncation(self):
        for failure in (SystemExit, io.BytesIO(b"OggS")):
            self.fetch.side_effect = [failure]
            with self.assertRaises((ValueError, SystemExit)):
                self.lib.run("install", self.ids)
            self.assertEqual(list(self.path.parent.iterdir()), [])

    def test_symlink(self):
        self.path.parent.symlink_to(self.root)
        with self.assertRaises(ValueError):
            self.lib.run("install", self.ids)
        self.fetch.assert_not_called()

    def test_unsafe_metadata(self):
        for key, value in [("title","../outside"),("group","/tmp"),("id","file.exe"),
                           ("size",-1),("sha256","bad"),("author","<img>")]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                catalog.validate(dict(self.lib.data, sounds=[dict(self.row, **{key:value})]))
        with self.assertRaises(ValueError):
            catalog.Redirect().redirect_request(None, None, None, None, None, "http://example.org")

    def test_invalid_refresh_preserves_cache(self):
        self.fetch.side_effect = [io.BytesIO(json.dumps(self.lib.data).encode()),io.BytesIO(b"bad")]
        self.lib.refresh()
        old = self.lib.cache.read_bytes()
        with self.assertRaises(ValueError):
            self.lib.refresh()
        self.assertEqual(old, self.lib.cache.read_bytes())


if __name__ == "__main__":
    unittest.main()
