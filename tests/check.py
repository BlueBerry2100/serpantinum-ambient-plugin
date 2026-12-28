"""Run with python3 -B tests/check.py. No session bus or sound output required."""
import json
import sys
from pathlib import Path

import numpy as np

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
import decoder


def catalogs():
    files = sorted((root / 'i18n').glob('*.json'))
    english = json.loads((root / 'i18n/en.json').read_text())
    assert len(files) == 26
    for f in files:
        data = json.loads(f.read_text())
        assert data.keys() == english.keys() and all(data.values()), f
        assert data['direction'] in ('ltr', 'rtl')
    print(len(files), 'catalogs,', len(english), 'keys each')


def check_file(f):
    source = decoder.decoder(f.as_uri(), 960)
    fallback = decoder.FFmpeg(f, 960)
    try:
        a = np.concatenate([source.read().copy() for _ in range(8)])
        b = np.concatenate([fallback.read() for _ in range(8)])
        assert np.isfinite(a).all() and np.std(a) > 0
        np.testing.assert_allclose(np.broadcast_to(a, b.shape), b, atol=0.001)
        if isinstance(source, decoder.Native):
            assert decoder.lib.sf_seek(source.handle, -960, 2) >= 0
            assert source.read() is not None
            np.testing.assert_allclose(source.read(), a[:960], atol=0.001)
        print(f.name, type(source).__name__, 'OK')
    finally:
        source.close()
        fallback.close()


if __name__ == '__main__':
    catalogs()
    for f in sorted((root / 'noise').glob('*.opus')):
        check_file(f)
    for directory in sys.argv[1:]:
        for f in sorted(Path(directory).resolve().glob('*.opus')):
            check_file(f)
