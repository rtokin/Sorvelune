"""Exercise the Linux native backdrop on a disposable Xvfb display."""
import argparse
import os
from pathlib import Path
import shlex
import signal
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageChops, ImageOps, ImageStat
from Xlib import X, Xatom, display, protocol
from Xlib.ext import xtest


def wait(fn, description):
    until = time.monotonic() + 12
    while time.monotonic() < until:
        value = fn()
        if value:
            return value
        time.sleep(0.06)
    raise RuntimeError('Timed out waiting for ' + description)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--assets', type=Path)
    args = parser.parse_args()
    root_dir = Path(__file__).resolve().parents[1]
    script = args.assets / 'native_x11.py' if args.assets else root_dir / 'app/linux/native_x11.py'
    art = args.assets / 'browser-backdrop/chat-backdrop.jpg' if args.assets else root_dir / 'design/art/chat-backdrop.jpg'
    # This test starts a window manager. Refuse an ordinary desktop or a shared X server.
    number = os.environ.get('DISPLAY', '').split(':')[-1].split('.')[0]
    if not number.isdigit():
        raise SystemExit('Run this test in an isolated Xvfb session.')
    lock = Path('/tmp/.X' + number + '-lock')
    owner = int(lock.read_text().strip())
    if Path('/proc', str(owner), 'exe').resolve().name != 'Xvfb':
        raise SystemExit('Run this test in an isolated Xvfb session.')
    d = display.Display()
    screen = d.screen()
    root = screen.root
    atom = d.intern_atom
    wm_check = atom('_NET_SUPPORTING_WM_CHECK')
    cm = atom('_NET_WM_CM_S%d' % d.get_default_screen())
    if root.get_full_property(wm_check, Xatom.WINDOW) or d.get_selection_owner(cm):
        raise SystemExit('The test needs a fresh Xvfb with no window manager or compositor.')
    processes = []
    try:
        with tempfile.TemporaryDirectory() as temp:
            env = dict(os.environ, XDG_SESSION_TYPE='x11', HOME=temp)
            env.pop('WAYLAND_DISPLAY', None)
            env['PATH'] = temp + os.pathsep + env['PATH']
            env['XDG_RUNTIME_DIR'] = temp
            for key, subdir in (('XDG_CONFIG_HOME', 'config'), ('XDG_DATA_HOME', 'data'),
                                ('XDG_STATE_HOME', 'state'), ('CODEX_HOME', 'codex')):
                env[key] = str(Path(temp) / subdir)
            # The test window is owned by this interpreter. The launcher resolves to its exact inode.
            (Path(temp) / 'ChatGPT').symlink_to(sys.executable)
            wrapper = Path(temp, 'codex-launcher')
            wrapper.write_text('#!/bin/sh\nexit 0\n')
            wrapper.chmod(0o755)
            Path(temp, 'chatgpt').symlink_to(wrapper)

            def spawn(*cmd):
                process = subprocess.Popen(cmd, env=env, stdout=subprocess.DEVNULL)
                processes.append(process)
                return process

            spawn('openbox')
            wait(lambda: root.get_full_property(wm_check, Xatom.WINDOW), 'Openbox')
            spawn('picom', '--config', '/dev/null', '--backend', 'xrender')
            wait(lambda: d.get_selection_owner(cm), 'picom')
            subprocess.run([sys.executable, script, '--check'], env=env, check=True)
            if args.assets:
                installer = args.assets.resolve().parent / 'install.py'
                subprocess.run([sys.executable, installer, 'install', 'codex', '--target', 'x11'], env=env, check=True)
                entry = Path(env['XDG_DATA_HOME']) / 'applications/sorvelune-codex.desktop'
                run = next(line[5:] for line in entry.read_text().splitlines() if line.startswith('Exec='))
                python, installed, artwork = shlex.split(run)
                assert Path(python).samefile(sys.executable)
                assert Path(installed).read_bytes() == script.read_bytes()
                assert Path(artwork).read_bytes() == art.read_bytes()
                script, art = Path(installed), Path(artwork)
            bad = subprocess.run([sys.executable, script, '--check'], env=dict(env, XDG_SESSION_TYPE='wayland'), stderr=subprocess.PIPE)
            assert bad.returncode and b'Wayland' in bad.stderr

            def window(title):
                win = root.create_window(0, 0, 520, 360, 0, screen.root_depth, X.InputOutput,
                                         X.CopyFromParent, background_pixel=0x343038,
                                         event_mask=X.ButtonPressMask)
                win.set_wm_name(title)
                win.set_wm_class('test', 'Test')
                win.change_property(atom('_NET_WM_PID'), Xatom.CARDINAL, 32, [os.getpid()])
                win.map()
                d.sync()
                wait(lambda: win.get_attributes().map_state == X.IsViewable, title)
                return win

            def focus(win):
                root.send_event(protocol.event.ClientMessage(window=win, client_type=atom('_NET_ACTIVE_WINDOW'),
                                data=(32, [2, X.CurrentTime, 0, 0, 0])), event_mask=X.SubstructureRedirectMask | X.SubstructureNotifyMask)
                d.flush()
                wait(lambda: root.get_full_property(atom('_NET_ACTIVE_WINDOW'), Xatom.WINDOW).value[0] == win.id, 'focus')

            target = window('Conversation')
            other = window('Other window')
            focus(target)
            gc = target.create_gc(foreground=0xffffff)
            target.fill_rectangle(gc, 5, 5, 12, 12)
            d.sync()
            opacity = atom('_NET_WM_WINDOW_OPACITY')
            def value(win):
                v = win.get_full_property(opacity, Xatom.CARDINAL)
                return v.value[0] if v is not None else None

            def capture():
                origin = root.translate_coords(target, 0, 0)
                raw = root.get_image(origin.x, origin.y, 520, 360, X.ZPixmap, 0xffffffff)
                return Image.frombytes('RGB', (520, 360), raw.data, 'raw', 'BGRX')

            time.sleep(.3)
            baseline = capture()
            helper = spawn(sys.executable, script, art)
            wait(lambda: value(target) == 0xd4d4d4d4, 'target opacity')
            time.sleep(.45)
            observed = capture()
            assert observed.getpixel((10, 10))[0] > 170, 'foreground lost contrast'
            with Image.open(art) as source:
                expected = Image.blend(ImageOps.fit(source.convert('RGB'), baseline.size, method=Image.BILINEAR,
                                       centering=(.80, .43)), baseline, 0xd4/255)
            observed_err = sum(ImageStat.Stat(ImageChops.difference(observed, expected)).mean) / 3
            absent_err = sum(ImageStat.Stat(ImageChops.difference(baseline, expected)).mean) / 3
            assert absent_err > 1 and observed_err < absent_err * .55, (observed_err, absent_err)
            print('Art under the native window: mean pixel error %.2f (unthemed %.2f)' % (observed_err, absent_err), flush=True)
            owner = d.get_selection_owner(atom('_SORVELUNE_CODEX_BACKDROP_S0'))
            assert owner.shape_get_rectangles(2).rectangles == [], 'portrait can intercept input'
            target.warp_pointer(75, 120)
            xtest.fake_input(d, X.ButtonPress, 1)
            xtest.fake_input(d, X.ButtonRelease, 1)
            d.sync()
            def click_received():
                while d.pending_events():
                    event = d.next_event()
                    if event.type == X.ButtonPress and event.window == target:
                        return True
                return False
            wait(click_received, 'click delivered to the conversation')
            root.send_event(protocol.event.ClientMessage(window=target, client_type=atom('WM_CHANGE_STATE'),
                            data=(32, [3, 0, 0, 0, 0])), event_mask=X.SubstructureRedirectMask | X.SubstructureNotifyMask)
            d.flush()
            wait(lambda: value(target) is None and target.get_attributes().map_state != X.IsViewable, 'minimize')
            target.map()
            d.sync()
            focus(target)
            wait(lambda: value(target) is not None, 'restore minimized window')
            focus(other)
            wait(lambda: value(target) is None, 'restore on focus loss')
            assert value(other) is None, 'unrelated window changed'
            focus(target)
            wait(lambda: value(target) is not None, 'reattach')
            target.change_property(opacity, Xatom.CARDINAL, 32, [0xdddddddd])
            d.sync()
            helper.wait(timeout=5)
            assert value(target) == 0xdddddddd, 'external preference overwritten'
            target.delete_property(opacity)
            d.sync()
            helper = spawn(sys.executable, script, art)
            wait(lambda: value(target) == 0xd4d4d4d4, 'reattach after opacity reset')
            os.kill(helper.pid, signal.SIGKILL)
            helper.wait(timeout=5)
            wait(lambda: value(target) is None, 'watchdog restoration')
            second = spawn(sys.executable, script, art)
            wait(lambda: value(target) == 0xd4d4d4d4, 'second launch')
            if args.assets:
                subprocess.run([sys.executable, installer, 'restore', 'codex'], env=env, check=True)
                assert not entry.exists()
            else:
                subprocess.run([sys.executable, script, '--stop'], env=env, check=True)
            second.wait(timeout=10)
            assert value(target) is None
            print('Focus, user-selected opacity, forced exit, and --stop passed.', flush=True)
    finally:
        for process in reversed(processes):
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=10)
        d.close()


if __name__ == '__main__':
    main()
