#!/usr/bin/env python3
"""shot_pin.py IMAGE — épingle une capture à l'écran (façon ShareX « Pin to screen »).

Glisser : déplacer · molette : zoom · Ctrl+molette : opacité
Ctrl+C : copier · double-clic, clic droit ou Échap : fermer
La fenêtre (app-id catalyst.shotpin) est flottante et épinglée via les règles niri / Hyprland.
"""
import subprocess
import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gtk  # noqa: E402

MAX_SIDE = 900  # taille d'ouverture maximale (px logiques)


class Pin(Gtk.ApplicationWindow):
    def __init__(self, app, path):
        super().__init__(application=app, title="Capture épinglée", decorated=False, resizable=False)
        self.path = path
        self.texture = Gdk.Texture.new_from_filename(path)
        w, h = self.texture.get_width(), self.texture.get_height()
        self.scale = min(1.0, MAX_SIDE / max(w, h))
        self.opacity = 1.0

        self.picture = Gtk.Picture.new_for_paintable(self.texture)
        self.picture.set_can_shrink(True)
        self.set_child(self.picture)
        self.apply_scale()

        css = Gtk.CssProvider()
        css.load_from_data(b"window { background: transparent; border: 2px solid #c9a24a; border-radius: 6px; }")
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        drag = Gtk.GestureClick(button=1)
        drag.connect("pressed", self.on_press)
        self.add_controller(drag)

        close = Gtk.GestureClick(button=3)
        close.connect("pressed", lambda *_: self.close())
        self.add_controller(close)

        scroll = Gtk.EventControllerScroll(flags=Gtk.EventControllerScrollFlags.VERTICAL)
        scroll.connect("scroll", self.on_scroll)
        self.add_controller(scroll)

        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", self.on_key)
        self.add_controller(keys)

    def apply_scale(self):
        w = max(48, int(self.texture.get_width() * self.scale))
        h = max(48, int(self.texture.get_height() * self.scale))
        self.picture.set_size_request(w, h)
        self.set_default_size(w, h)

    def on_press(self, gesture, n_press, x, y):
        if n_press == 2:
            self.close()
            return
        surface = self.get_surface()
        event = gesture.get_current_event()
        if isinstance(surface, Gdk.Toplevel) and event is not None:
            surface.begin_move(event.get_device(), 1, x, y, event.get_time())

    def on_scroll(self, ctrl, _dx, dy):
        if ctrl.get_current_event_state() & Gdk.ModifierType.CONTROL_MASK:
            self.opacity = min(1.0, max(0.2, self.opacity - dy * 0.1))
            self.set_opacity(self.opacity)
        else:
            self.scale = min(4.0, max(0.1, self.scale * (0.9 if dy > 0 else 1.1)))
            self.apply_scale()
        return True

    def on_key(self, _ctrl, keyval, _code, state):
        if keyval == Gdk.KEY_Escape:
            self.close()
        elif keyval in (Gdk.KEY_c, Gdk.KEY_C) and state & Gdk.ModifierType.CONTROL_MASK:
            with open(self.path, "rb") as f:
                subprocess.run(["wl-copy", "--type", "image/png"], stdin=f, check=False)
        elif keyval in (Gdk.KEY_plus, Gdk.KEY_KP_Add, Gdk.KEY_equal):
            self.scale = min(4.0, self.scale * 1.1)
            self.apply_scale()
        elif keyval in (Gdk.KEY_minus, Gdk.KEY_KP_Subtract):
            self.scale = max(0.1, self.scale * 0.9)
            self.apply_scale()
        elif keyval == Gdk.KEY_0:
            self.scale = 1.0
            self.apply_scale()
        return True


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    app = Gtk.Application(application_id="catalyst.shotpin", flags=0)
    # plusieurs épingles en même temps : pas d'instance unique
    app.set_flags(app.get_flags() | 4)  # G_APPLICATION_NON_UNIQUE
    app.connect("activate", lambda a: Pin(a, sys.argv[1]).present())
    return app.run([sys.argv[0]])


if __name__ == "__main__":
    sys.exit(main())
