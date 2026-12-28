"""Streaming stereo blocks. Use libsndfile for native 48 kHz sources if available."""
import ctypes as ct
import os
from pathlib import Path
import subprocess as sp
from gi.repository import GLib

import numpy as np


class Info(ct.Structure):
    _fields_ = [('frames', ct.c_int64)] + [
        (k, ct.c_int) for k in ('rate', 'channels', 'format', 'sections', 'seekable')]


def load_library():
    try:
        lib = ct.CDLL('libsndfile.so.1')
        for name, result, args in (
            ('sf_open', ct.c_void_p, [ct.c_char_p, ct.c_int, ct.POINTER(Info)]),
            ('sf_readf_float', ct.c_int64, [ct.c_void_p, ct.c_void_p, ct.c_int64]),
            ('sf_seek', ct.c_int64, [ct.c_void_p, ct.c_int64, ct.c_int]),
            ('sf_close', ct.c_int, [ct.c_void_p])):
            fn = getattr(lib, name)
            fn.restype, fn.argtypes = result, args
        return lib
    except (OSError, AttributeError):
        return None


lib = load_library()


class Native:
    def __init__(self, handle, channels, frames):
        self.handle = handle
        self.buf = np.empty((frames, channels), dtype=np.float32)

    def read(self):
        offset = 0
        while offset < len(self.buf):
            tail = self.buf[offset:]
            count = lib.sf_readf_float(self.handle, tail.ctypes.data, len(tail))
            if count == 0 and lib.sf_seek(self.handle, 0, os.SEEK_SET) == 0:
                count = lib.sf_readf_float(self.handle, tail.ctypes.data, len(tail))
            if count <= 0:
                return None
            offset += count
            if offset < len(self.buf) and lib.sf_seek(self.handle, 0, os.SEEK_SET) != 0:
                return None
        # Match FFmpeg's mono-to-stereo pan law before NumPy broadcasts the channel.
        if self.buf.shape[1] == 1:
            self.buf *= 2 ** -0.5
        return self.buf

    def close(self):
        if self.handle:
            lib.sf_close(self.handle)
            self.handle = None


class FFmpeg:
    def __init__(self, path, frames):
        self.size = frames * 8
        self.process = sp.Popen([
            'ffmpeg', '-nostdin', '-loglevel', 'error', '-threads', '1',
            '-protocol_whitelist', 'file', '-stream_loop', '-1', '-i', str(path),
            '-map', '0:a:0', '-vn', '-ar', '48000', '-ac', '2', '-f', 'f32le', 'pipe:1'],
            stdout=sp.PIPE, stdin=sp.DEVNULL)

    def read(self):
        raw = self.process.stdout.read(self.size)
        if len(raw) == self.size:
            return np.frombuffer(raw, dtype='<f4').reshape(-1, 2)
        return None

    def close(self):
        stop_child(self.process)


def decoder(url, frames):
    try:
        filename, host = GLib.filename_from_uri(url)
    except GLib.Error as exc:
        raise ValueError('Expected a local audio file') from exc
    path = Path(filename)
    if host or not path.is_file():
        raise ValueError('Expected a local audio file')
    if lib and path.suffix.lower() == '.opus':
        info = Info()
        handle = lib.sf_open(os.fsencode(path), 0x10, ct.byref(info))
        if handle:
            if info.rate == 48000 and info.channels in (1, 2) and info.seekable and info.frames >= frames:
                return Native(handle, info.channels, frames)
            lib.sf_close(handle)
    return FFmpeg(path, frames)


def stop_child(p):
    if p is None:
        return
    if p.poll() is None:
        p.terminate()
        try:
            p.wait(timeout=0.35)
        except sp.TimeoutExpired:
            p.kill()
            p.wait()
    for pipe in (p.stdout, p.stdin):
        if pipe:
            try:
                pipe.close()
            except BrokenPipeError:
                pass
