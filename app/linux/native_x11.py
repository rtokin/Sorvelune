"""Display Sorvelune under the focused native ChatGPT/Codex window on X11."""
import argparse
import os
from pathlib import Path
import select
import shutil
import signal
import subprocess
import sys
import time

if __name__ == '__main__' and sys.argv[1:] == ['--stop'] and not os.getenv('DISPLAY'):
    sys.exit(0)
try:
    from PIL import Image, ImageOps
    from Xlib import X, Xatom, display, error, protocol
    from Xlib.ext import shape
except ImportError:
    sys.exit('The X11 launcher requires Python Xlib and Pillow. On Ubuntu or Debian install python3-xlib and python3-pil.')


FULL = 0xffffffff
OPACITY = 0xd4d4d4d4
MARK = '_SORVELUNE_CODEX_OPACITY'
STOP = '_SORVELUNE_CODEX_STOP'


def prop(window, atom, type_id):
    value = window.get_full_property(atom, type_id)
    return list(value.value) if value is not None else []


def client_paths():
    command = shutil.which('chatgpt')
    if command:
        wrapper = Path(command).resolve()
        binary = wrapper.with_name('ChatGPT')
        if wrapper.name in ('codex-launcher', 'ChatGPT') and binary.is_file() and os.access(binary, os.X_OK):
            return command, binary
    raise ValueError('Install the official Linux ChatGPT package and check that chatgpt is on PATH.')


def belongs_to(window, atom, binary):
    ids = prop(window, atom, Xatom.CARDINAL)
    if len(ids) != 1:
        return False
    try:
        proc = Path('/proc', str(ids[0]))
        return proc.stat().st_uid == os.getuid() and (proc / 'exe').samefile(binary)
    except OSError:
        return False


def release_opacity(d, target, owner):
    marker = d.intern_atom(MARK)
    opacity = d.intern_atom('_NET_WM_WINDOW_OPACITY')
    saved = prop(target, marker, Xatom.CARDINAL)
    if len(saved) != 2 or saved[0] != owner:
        return
    if prop(target, opacity, Xatom.CARDINAL) == [OPACITY]:
        if saved[1]:
            target.change_property(opacity, Xatom.CARDINAL, 32, [FULL])
        else:
            target.delete_property(opacity)
    target.delete_property(marker)
    d.sync()


def guard(read_fd):
    # The pipe closes even after SIGKILL. Only clear a property our window still owns.
    last = ''
    with os.fdopen(read_fd) as records:
        for last in records:
            pass
    if last.strip():
        target, owner = map(int, last.split())
        d = display.Display()
        try:
            release_opacity(d, d.create_resource_object('window', target), owner)
        except error.BadWindow:
            pass
        finally:
            d.close()


class Portrait:
    def __init__(self, d, picture):
        self.d = d
        screen = d.screen()
        self.root = screen.root
        self.layer = self.root.create_window(0, 0, 1, 1, 0, screen.root_depth, X.InputOutput,
                                             X.CopyFromParent, override_redirect=True, background_pixel=0)
        self.layer.set_wm_name('Sorvelune portrait')
        self.layer.shape_rectangles(shape.SO.Set, shape.SK.Input, X.Unsorted, 0, 0, [])
        self.image = picture
        self.size = None
        self.rectangle = None
        self.attached = False
        self.target = None
        self.opacity = d.intern_atom('_NET_WM_WINDOW_OPACITY')
        self.owner = d.intern_atom(MARK)

    def hide(self):
        if self.attached:
            try:
                release_opacity(self.d, self.target, self.layer.id)
            except error.BadWindow:
                pass
        self.layer.unmap()
        self.rectangle = None
        self.attached = False
        self.d.flush()

    def show(self, window):
        # Preserve compositor rules and window opacity set by another utility.
        previous = prop(window, self.opacity, Xatom.CARDINAL)
        if self.attached and previous != [OPACITY]:
            # A user or the window manager changed the setting. Stop tracking this window.
            return False
        if not self.attached and (previous not in ([], [FULL]) or prop(window, self.owner, Xatom.CARDINAL)):
            return True
        bounds = window.get_geometry()
        size = (bounds.width, bounds.height)
        if not (32 <= size[0] <= 16384 and 32 <= size[1] <= 16384 and size[0] * size[1] <= 36000000):
            self.hide()
            return True
        position = self.root.translate_coords(window, 0, 0)
        rect = (position.x, position.y, size)
        if self.size != size:
            pix = self.layer.create_pixmap(*size, 24)
            gc = pix.create_gc()
            try:
                scaled = ImageOps.fit(self.image, size, method=Image.Resampling.BILINEAR if hasattr(Image, 'Resampling') else Image.BILINEAR,
                                      centering=(0.80, 0.43))
                pix.put_pil_image(gc, 0, 0, scaled)
                self.layer.change_attributes(background_pixmap=pix)
            finally:
                gc.free()
                pix.free()
            self.size = size
        if self.rectangle != rect:
            self.layer.configure(x=position.x, y=position.y, width=size[0], height=size[1])
            self.layer.clear_area()
            self.rectangle = rect
        if not self.attached:
            self.layer.map()
        # A reparenting WM stacks its decoration frame among the root children.
        frame = window
        while True:
            parent = frame.query_tree().parent
            if parent == self.root:
                break
            frame = parent
        self.layer.configure(sibling=frame, stack_mode=X.Below)
        if not self.attached:
            window.change_property(self.owner, Xatom.CARDINAL, 32, [self.layer.id, int(previous == [FULL])])
            window.change_property(self.opacity, Xatom.CARDINAL, 32, [OPACITY])
            self.attached = True
        self.d.flush()
        return True


def session(d):
    if os.environ.get('XDG_SESSION_TYPE', '').lower() == 'wayland' or os.environ.get('WAYLAND_DISPLAY'):
        raise ValueError('This launcher requires an X11 login session. Use the web or kitty launcher on Wayland.')
    cm = d.intern_atom('_NET_WM_CM_S%d' % d.get_default_screen())
    if (not d.get_selection_owner(cm) or not d.has_extension('SHAPE') or d.screen().root_depth != 24
            or not prop(d.screen().root, d.intern_atom('_NET_SUPPORTING_WM_CHECK'), Xatom.WINDOW)):
        raise ValueError('Start a compositing X11 window manager on a 24-bit TrueColor display.')
    return cm


def track(d, art_path, binary, command, report):
    cm = session(d)
    root = d.screen().root
    with Image.open(art_path) as artwork:
        portrait = Portrait(d, artwork.convert('RGB'))
    selection = d.intern_atom('_SORVELUNE_CODEX_BACKDROP_S%d' % d.get_default_screen())
    d.grab_server()
    try:
        running = bool(d.get_selection_owner(selection))
        if not running:
            portrait.layer.set_selection_owner(selection, X.CurrentTime)
            d.sync()
    finally:
        d.ungrab_server()
        d.flush()
    if command:
        subprocess.Popen([command], close_fds=True, start_new_session=True)
    if running:
        return
    active_atom = d.intern_atom('_NET_ACTIVE_WINDOW')
    pid_atom = d.intern_atom('_NET_WM_PID')
    kind = d.intern_atom('_NET_WM_WINDOW_TYPE')
    normal = d.intern_atom('_NET_WM_WINDOW_TYPE_NORMAL')
    stop = d.intern_atom(STOP)
    deadline = time.monotonic() + 60
    try:
        while portrait.target or time.monotonic() < deadline:
            while d.pending_events():
                event = d.next_event()
                if event.type == X.SelectionClear or (event.type == X.ClientMessage and event.client_type == stop):
                    return
            if not d.get_selection_owner(cm):
                return
            focused = prop(root, active_atom, Xatom.WINDOW)
            if portrait.target is None and focused:
                candidate = d.create_resource_object('window', focused[0])
                try:
                    types = prop(candidate, kind, Xatom.ATOM)
                    if (not types or types[0] == normal) and belongs_to(candidate, pid_atom, binary):
                        portrait.target = candidate
                        report.write('%d %d\n' % (candidate.id, portrait.layer.id))
                        report.flush()
                except error.BadWindow:
                    pass
            if portrait.target is not None:
                try:
                    target = portrait.target
                    if not belongs_to(target, pid_atom, binary):
                        return
                    if focused == [target.id] and target.get_attributes().map_state == X.IsViewable:
                        if not portrait.show(target):
                            return
                    elif portrait.attached:
                        portrait.hide()
                except error.BadWindow:
                    return
            select.select([d.fileno()], [], [], 0.12)
    finally:
        portrait.hide()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument('--check', action='store_true')
    action.add_argument('--stop', action='store_true')
    action.add_argument('--guard', type=int, help=argparse.SUPPRESS)
    action.add_argument('art', nargs='?', type=Path)
    args = parser.parse_args()
    if args.guard is not None:
        guard(args.guard)
        return
    if not os.getenv('DISPLAY'):
        raise ValueError('Open this launcher from an X11 desktop with a running compositor.')
    d = display.Display()
    try:
        if args.stop:
            key = d.intern_atom('_SORVELUNE_CODEX_BACKDROP_S%d' % d.get_default_screen())
            owner = d.get_selection_owner(key)
            if owner:
                owner.send_event(protocol.event.ClientMessage(window=owner, client_type=d.intern_atom(STOP), data=(32, [0]*5)))
                d.sync()
                deadline = time.monotonic() + 3
                while d.get_selection_owner(key) == owner:
                    if time.monotonic() >= deadline:
                        raise ValueError('Close the themed ChatGPT window to finish restoring its opacity.')
                    time.sleep(.04)
            return
        session(d)
        command, binary = client_paths()
        if args.check:
            return
        read_fd, write_fd = os.pipe()
        child = subprocess.Popen([sys.executable, __file__, '--guard', str(read_fd)], pass_fds=(read_fd,), start_new_session=True)
        os.close(read_fd)
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
        with os.fdopen(write_fd, 'w') as report:
            track(d, args.art, binary, command, report)
        child.wait(timeout=5)
    finally:
        d.close()


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, error.DisplayConnectionError) as failure:
        sys.exit(str(failure))
