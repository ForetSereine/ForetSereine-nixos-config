#!/usr/bin/env python3
"""Fenêtre de type « bureau » pour un fond d'écran vidéo.

Usage : fenetre-bureau X Y LARGEUR HAUTEUR -- commande … WID …
Crée une fenêtre sans bordure, de type DESKTOP : le gestionnaire de fenêtres
la garde tout en bas (sous la barre des tâches et toutes les fenêtres), hors de
la barre des tâches. Lance la commande (mpv) en remplaçant WID par l'identifiant
X11 de la fenêtre, et se ferme avec elle.
"""

import signal
import subprocess
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GdkX11", "3.0")
from gi.repository import Gdk, GdkX11, GLib, Gtk  # noqa: E402,F401

try:
    gi.require_version("GLibUnix", "2.0")
    from gi.repository import GLibUnix  # noqa: E402

    ajouter_signal = GLibUnix.signal_add
except (ValueError, ImportError):
    ajouter_signal = GLib.unix_signal_add

sep = sys.argv.index("--")
x, y, largeur, hauteur = (int(v) for v in sys.argv[1:sep])
commande = sys.argv[sep + 1 :]

fenetre = Gtk.Window(title="fond-anime")
fenetre.set_type_hint(Gdk.WindowTypeHint.DESKTOP)
fenetre.set_decorated(False)
fenetre.set_skip_taskbar_hint(True)
fenetre.set_skip_pager_hint(True)
fenetre.set_accept_focus(False)
fenetre.set_keep_below(True)
fenetre.stick()
fenetre.move(x, y)
fenetre.set_default_size(largeur, hauteur)
fenetre.set_app_paintable(True)  # c'est mpv qui dessine, pas GTK
fenetre.connect("draw", lambda *_: True)
fenetre.connect("destroy", Gtk.main_quit)
fenetre.show_all()
fenetre.move(x, y)
fenetre.resize(largeur, hauteur)

wid = str(fenetre.get_window().get_xid())
proc = subprocess.Popen([wid if a == "WID" else a for a in commande])


def fin(*_):
    if proc.poll() is None:
        proc.terminate()
    Gtk.main_quit()


GLib.child_watch_add(GLib.PRIORITY_DEFAULT, proc.pid, fin)
for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
    ajouter_signal(GLib.PRIORITY_DEFAULT, s, fin)
Gtk.main()
