"""Ambient audio engine. JSON lines over the plugin's private stdin/stdout."""
import json
import queue
import signal
import subprocess as sp
import sys
import threading
from pathlib import Path
from shutil import which

try:
    import numpy as np
    from gi.repository import GLib, Gio
    from decoder import decoder, stop_child
except ImportError as exc:
    print(json.dumps({"missing": exc.name or "PyGObject", "pythonPackage": True}), flush=True)
    sys.exit(1)

for program in ("pacat", "pactl", "ffmpeg"):
    if not which(program):
        print(json.dumps({"missing": program}), flush=True)
        sys.exit(1)

try:
    from gi.repository import GLibUnix
    signal_add = GLibUnix.signal_add
except ImportError:
    signal_add = GLib.unix_signal_add

V = GLib.Variant
ROOT = 'org.mpris.MediaPlayer2'
PLAYER = ROOT + '.Player'
PATH = '/org/mpris/MediaPlayer2'
BUS = ROOT + '.ambient'
FRAMES = 960
RAMP = np.linspace(0, 1, FRAMES, dtype='f4')[:, None]
commands = queue.SimpleQueue()
loop = GLib.MainLoop()


def emit(**message):
    print(json.dumps(message), flush=True)


def output():
    try:
        sinks = sp.check_output(['pactl', 'list', 'short', 'sinks'], text=True, timeout=2)
    except (OSError, sp.SubprocessError):
        sinks = ''
    eq = any(line.split()[1:2] == ['serpantinum_sink'] for line in sinks.splitlines())
    args = ['pacat', '--playback', '--raw', '--format=float32le', '--channels=2',
            '--rate=48000', '--latency-msec=75', '--client-name=Ambient',
            '--stream-name=Ambient', '--property=application.id=blueberry.ambient',
            '--property=application.icon_name=audio-x-generic', '--property=media.role=music']
    if eq:
        args += ['--device=serpantinum_sink']
    proc = sp.Popen(args, stdin=sp.PIPE)
    GLib.idle_add(lambda: emit(route='serpantinum_sink' if eq else 'default'))
    return proc


def audio():
    voices, gains, failed = {}, {}, set()
    sink = None
    state = None
    block = np.empty((FRAMES, 2), dtype="<f4")
    try:
        while True:
            if sink is None or not commands.empty():
                state = commands.get()
                while not commands.empty():
                    state = commands.get()
                if state is None:
                    return
                tracks = {t['key']: t for t in state['tracks']}
                failed.intersection_update(tracks)
                for key in list(voices):
                    if key not in tracks or state.get('stopped'):
                        voices.pop(key).close()
                        gains.pop(key, None)
                if not state['playing'] or not tracks:
                    stop_child(sink)
                    sink = None
                    gains.clear()
                    failed.clear()
                    continue
                for key, track in tracks.items():
                    if key not in voices and key not in failed:
                        try:
                            voices[key] = decoder(track['url'], FRAMES)
                        except (OSError, ValueError):
                            failed.add(key)
                            GLib.idle_add(lambda k=key: emit(error=k))
                if not voices:
                    GLib.idle_add(lambda: emit(action='Pause'))
                    stop_child(sink)
                    sink = None
                    continue
                if sink is None:
                    sink = output()
            block.fill(0)
            for key, process in list(voices.items()):
                samples = process.read()
                if samples is None:
                    voices.pop(key).close()
                    failed.add(key)
                    GLib.idle_add(lambda k=key: emit(error=k))
                    continue
                target = tracks[key]['level'] * state['master'] / 10000
                previous = gains.get(key, 0)
                block += samples * (target if previous == target else previous + RAMP * (target - previous))
                gains[key] = target
            if not voices:
                GLib.idle_add(lambda: emit(action='Pause'))
                stop_child(sink)
                sink = None
                continue
            np.clip(block, -1, 1, out=block)
            sink.stdin.write(memoryview(block).cast("B"))
    except Exception as exc:
        print(exc, file=sys.stderr)
        GLib.idle_add(lambda: emit(fatal=True))
        GLib.idle_add(loop.quit)
    finally:
        stop_child(sink)
        for p in voices.values():
            p.close()


root = dict(CanQuit=False, CanRaise=True, HasTrackList=False, Identity='Ambient',
            SupportedUriSchemes=V('as', []), SupportedMimeTypes=V('as', []))
player = dict(PlaybackStatus='Paused', LoopStatus='Track', Rate=1.0, Shuffle=False,
              Metadata=V('a{sv}', {}), Volume=0.45, Position=V('x', 0),
              MinimumRate=1.0, MaximumRate=1.0, CanGoNext=False, CanGoPrevious=False,
              CanPlay=True, CanPause=True, CanSeek=False, CanControl=True)


def variant(value):
    if isinstance(value, V):
        return value
    return V({str:'s', bool:'b', float:'d'}[type(value)], value)


def method(conn, sender, path, iface, name, args, invocation):
    if name in ('PlayPause', 'Play', 'Pause', 'Stop', 'Raise'):
        emit(action=name)
    invocation.return_value(None)


def get_prop(conn, sender, path, iface, name):
    return variant((root if iface == ROOT else player)[name])


def set_prop(conn, sender, path, iface, name, value):
    if name == 'Volume':
        emit(volume=round(max(0, min(1, value.unpack())) * 100))
        return True
    return False


def register(iface, props, methods):
    xml = '<node><interface name="' + iface + '">'
    for key, value in props.items():
        access = 'readwrite' if key == 'Volume' else 'read'
        xml += f'<property name="{key}" type="{variant(value).get_type_string()}" access="{access}"/>'
    for name in methods.split():
        xml += f'<method name="{name}"/>'
    xml += '</interface></node>'
    info = Gio.DBusNodeInfo.new_for_xml(xml)
    bus.register_object(PATH, info.interfaces[0], method, get_prop, set_prop)


def update(state):
    names = [t['title'] for t in state['tracks']]
    meta = {'mpris:trackid': V('o', PATH + '/Track/Mix'),
            'xesam:title': V('s', ' · '.join(names) or 'Ambient'),
            'xesam:artist': V('as', ['Ambient']), 'xesam:album': V('s', state.get('album', 'Ambient')),
            'mpris:artUrl': V('s', Path(__file__).with_name('cover.svg').resolve().as_uri())}
    new = dict(PlaybackStatus='Playing' if state['playing'] else ('Stopped' if state.get('stopped') else 'Paused'),
               Volume=state['master']/100, Metadata=V('a{sv}', meta))
    changes = {k: variant(v) for k,v in new.items() if v != player[k]}
    player.update(new)
    if changes:
        bus.emit_signal(None, PATH, 'org.freedesktop.DBus.Properties', 'PropertiesChanged',
                        V('(sa{sv}as)', (PLAYER, changes, [])))
    commands.put(state)


def read_input():
    try:
        for line in sys.stdin:
            GLib.idle_add(update, json.loads(line))
    finally:
        GLib.idle_add(loop.quit)


bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
register(ROOT, root, 'Raise Quit')
register(PLAYER, player, 'Play Pause PlayPause Stop Next Previous')
owner = Gio.bus_own_name_on_connection(bus, BUS, Gio.BusNameOwnerFlags.NONE, None, None)
signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
worker = threading.Thread(target=audio, daemon=True)
worker.start()
threading.Thread(target=read_input, daemon=True).start()
emit(ready=True)
try:
    loop.run()
finally:
    Gio.bus_unown_name(owner)
    commands.put(None)
    worker.join(2)
