"""Manage optional Ambient packs. Network access only for refresh and install."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import sys
import tempfile
from urllib.parse import urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request

REPO = "BlueBerry2100/serpantinum-ambient-sounds"
INDEX = f"https://raw.githubusercontent.com/{REPO}/main/catalog.json"
ASSETS = f"https://github.com/{REPO}/releases/download"
LIMIT = 256 * 1024
MAX_SOUND = 256 * 1024 * 1024


class Redirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        dest = urlsplit(newurl)
        if dest.scheme != "https" or dest.netloc not in {
            "github.com", "raw.githubusercontent.com", "release-assets.githubusercontent.com",
            "objects.githubusercontent.com"
        }:
            raise ValueError("redirect")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def fetch(url):
    return build_opener(Redirect()).open(Request(url, headers={"User-Agent": "Ambient/2.4"}), timeout=20)


def validate(data):
    if not isinstance(data, dict) or data["schema"] != 1 or not re.fullmatch(r"v\d+\.\d+\.\d+", data["release"]):
        raise ValueError("schema")
    ids, paths = set(), set()
    if not isinstance(data["sounds"], list) or not 1 <= len(data["sounds"]) <= 200:
        raise ValueError("count")
    for item in data["sounds"]:
        if set(item) != {"id","title","group","size","sha256","author","license"}:
            raise ValueError("fields")
        for field in ("title", "group", "author", "license"):
            if not re.fullmatch(r"[\w][\w .()-]{0,62}", item[field]) or item[field].endswith((" ", ".")):
                raise ValueError("name")
        key = item["id"]
        path = (item["group"].casefold(), item["title"].casefold())
        if key in ids or path in paths or not re.fullmatch("[a-z][a-z0-9-]{0,63}", key):
            raise ValueError("id")
        ids.add(key)
        paths.add(path)
        if type(item["size"]) is not int or not 0 < item["size"] <= MAX_SOUND:
            raise ValueError("size")
        if not re.fullmatch("[a-f0-9]{64}", item["sha256"]):
            raise ValueError("digest")
    return data


def write_json(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as f:
        temp = Path(f.name)
        try:
            json.dump(data, f)
            f.flush()
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(131072), b""):
            h.update(chunk)
    return h.hexdigest()


def emit(**msg):
    print(json.dumps(msg), flush=True)


class Library:
    def __init__(self, root):
        self.root = root
        self.cache = root / ".ambient-catalog.json"
        self.receipts = root / ".ambient-installed.json"
        for path in (self.cache, self.receipts):
            if path.is_symlink():
                raise ValueError("symlink")
        self.data = validate(json.loads(Path(__file__).with_name("catalog.json").read_text()))
        if self.cache.exists():
            cached = validate(json.loads(self.cache.read_text()))
            if version(cached) >= version(self.data):
                self.data = cached
        self.owned = json.loads(self.receipts.read_text()) if self.receipts.exists() else {}

    def refresh(self):
        with fetch(INDEX) as response:
            raw = response.read(LIMIT+1)
        if len(raw) > LIMIT:
            raise ValueError("index")
        data = validate(json.loads(raw))
        if version(data) < version(self.data):
            raise ValueError("older")
        write_json(self.cache, data)
        self.data = data

    def path(self, row):
        return self.root / row["group"] / (row["title"] + ".opus")

    def status(self, row, verify=False):
        path = self.path(row)
        if path.parent.is_symlink() or path.is_symlink() or (path.parent.exists() and not path.parent.is_dir()):
            return "conflict"
        if not path.exists():
            return "new"
        receipt = self.owned.get(row["id"])
        if not path.is_file() or not receipt or receipt["path"] != str(path.relative_to(self.root)):
            return "conflict"
        if path.stat().st_size != receipt["size"] or (verify and digest(path) != receipt["sha256"]):
            return "conflict"
        return "installed" if receipt["sha256"] == row["sha256"] else "update"

    def report(self):
        emit(rows=[dict(r, status=self.status(r)) for r in self.data["sounds"]], release=self.data["release"])

    def remove(self, row):
        if self.status(row, True) not in ("installed", "update"):
            raise ValueError("conflict")
        path = self.path(row)
        path.unlink()
        del self.owned[row["id"]]
        write_json(self.receipts, self.owned)

    def install(self, row, done, total):
        state = self.status(row, True)
        if state not in ("new", "update"):
            raise ValueError("conflict")
        path = self.path(row)
        path.parent.mkdir(exist_ok=True)
        url = f'{ASSETS}/{self.data["release"]}/{row["id"]}.opus'
        with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".ambient-", delete=False) as f:
            tmp = Path(f.name)
            try:
                h = hashlib.sha256()
                count = 0
                with fetch(url) as stream:
                    while block := stream.read(131072):
                        count += len(block)
                        if count > row["size"]:
                            raise ValueError("size")
                        h.update(block)
                        f.write(block)
                        emit(current=row["id"], done=done+count, total=total)
                f.flush()
                with tmp.open("rb") as check:
                    header = check.read(64)
                if (count != row["size"] or h.hexdigest() != row["sha256"]
                        or not header.startswith(b"OggS") or b"OpusHead" not in header):
                    raise ValueError("integrity")
                if self.status(row, True) != state:
                    raise ValueError("conflict")
                if state == "new":
                    os.link(tmp, path)
                else:
                    os.replace(tmp, path)
                self.owned[row["id"]] = dict(path=str(path.relative_to(self.root)),
                                             sha256=row["sha256"], size=count)
                write_json(self.receipts, self.owned)
            finally:
                tmp.unlink(missing_ok=True)

    def run(self, action, ids):
        if action == "refresh":
            self.refresh()
        elif action == "install":
            rows = [r for r in self.data["sounds"] if r["id"] in ids]
            if not rows or len(rows) != len(ids):
                raise ValueError("selection")
            total = sum(r["size"] for r in rows)
            done = 0
            for row in rows:
                self.install(row, done, total)
                done += row["size"]
        elif action == "remove" and len(ids) == 1:
            self.remove(next(r for r in self.data["sounds"] if r["id"] == ids[0]))
        elif action != "list":
            raise ValueError("command")


def version(data):
    return tuple(map(int, data["release"][1:].split(".")))


def cancel(*_):
    raise SystemExit(1)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, cancel)
    library = None
    try:
        root = Path(sys.argv[1])
        root.mkdir(parents=True, exist_ok=True)
        # Multiple monitors can open the same catalog. Serialize writes.
        lock = os.open(root, os.O_RDONLY | os.O_DIRECTORY)
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        library = Library(root)
        library.run(sys.argv[2], sys.argv[3:])
    except Exception as exc:
        emit(error="collision" if str(exc) == "conflict" else "catalogError")
    if library:
        library.report()
