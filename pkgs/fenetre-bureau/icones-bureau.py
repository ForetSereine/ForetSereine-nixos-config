#!/usr/bin/env python3
"""Icônes du bureau par-dessus un fond d'écran animé.

Pendant un fond animé, xfdesktop (le bureau XFCE) est arrêté : il ne sait pas
rendre son fond transparent. Ce programme le remplace pour les icônes :
Dossier personnel, Système de fichiers, Corbeille et le contenu du dossier
Bureau, en colonnes à gauche de l'écran principal.

Fenêtre de type « bureau » DÉCOUPÉE à la forme exacte des icônes et de leurs
noms (extension X Shape) : ailleurs, elle n'existe pas, le fond animé reste
visible et les clics vont au bureau — avec ou sans compositeur.
Double-clic : ouvrir. Le dossier Bureau est surveillé.
Usage : icones-bureau X Y LARGEUR HAUTEUR
"""

import os
import signal
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("PangoCairo", "1.0")
gi.require_foreign("cairo")
import cairo  # noqa: E402
from gi.repository import Gdk, Gio, GLib, Gtk, Pango, PangoCairo  # noqa: E402

try:
    gi.require_version("GLibUnix", "2.0")
    from gi.repository import GLibUnix  # noqa: E402

    ajouter_signal = GLibUnix.signal_add
except (ValueError, ImportError):
    ajouter_signal = GLib.unix_signal_add
try:
    gi.require_version("GioUnix", "2.0")
    from gi.repository import GioUnix  # noqa: E402

    DesktopAppInfo = GioUnix.DesktopAppInfo
except (ValueError, ImportError):
    DesktopAppInfo = Gio.DesktopAppInfo

CASE_L, CASE_H = 104, 100  # taille d'une case
ICONE = 48
MARGE = 12

x0, y0, largeur, hauteur = (int(v) for v in sys.argv[1:5])


class Element:
    def __init__(self, nom, gicon, ouvrir):
        self.nom, self.gicon, self.ouvrir = nom, gicon, ouvrir
        self.rect = (0, 0, 0, 0)


def elements():
    maison = GLib.get_home_dir()
    liste = [
        Element("Dossier personnel", Gio.ThemedIcon.new("user-home"), ("uri", Gio.File.new_for_path(maison).get_uri())),
        Element("Système de fichiers", Gio.ThemedIcon.new("drive-harddisk"), ("uri", "file:///")),
        Element("Corbeille", Gio.ThemedIcon.new("user-trash"), ("uri", "trash:///")),
    ]
    bureau = GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DESKTOP)
    if bureau and bureau != maison and os.path.isdir(bureau):
        for f in sorted(os.listdir(bureau), key=str.lower):
            if f.startswith("."):
                continue
            chemin = os.path.join(bureau, f)
            app = None
            if f.endswith(".desktop"):
                try:
                    app = DesktopAppInfo.new_from_filename(chemin)
                except (TypeError, GLib.Error):
                    app = None  # fichier .desktop illisible : affiché comme un fichier
            if app is not None:
                gicon = app.get_icon() or Gio.ThemedIcon.new("application-x-executable")
                liste.append(Element(app.get_display_name(), gicon, ("app", app)))
            else:
                fichier = Gio.File.new_for_path(chemin)
                try:
                    info = fichier.query_info("standard::icon", Gio.FileQueryInfoFlags.NONE, None)
                    gicon = info.get_icon()
                except GLib.Error:
                    gicon = Gio.ThemedIcon.new("text-x-generic")
                liste.append(Element(f, gicon, ("uri", fichier.get_uri())))
    return liste


class Bureau(Gtk.Window):
    def __init__(self):
        super().__init__(title="icones-bureau")
        self.set_type_hint(Gdk.WindowTypeHint.DESKTOP)
        self.set_decorated(False)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        self.set_accept_focus(False)
        self.set_keep_below(True)
        self.stick()
        # Pas de transparence (fenêtre 32 bits) : la découpe X Shape suffit, et
        # une fenêtre transparente sans vrai compositeur noircit tout l'écran
        self.set_app_paintable(True)
        self.add_events(
            Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.LEAVE_NOTIFY_MASK
        )
        self.connect("draw", self.dessiner)
        self.connect("button-press-event", self.clic)
        self.connect("motion-notify-event", self.survol)
        self.connect("leave-notify-event", lambda *_: self.marquer(None, self.choisi))
        self.connect("destroy", Gtk.main_quit)
        self.connect("realize", lambda *_: self.recharger())
        self.survole = self.choisi = None
        self.liste = []
        self.image = None
        bureau = GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DESKTOP)
        self.moniteur = None
        if bureau and os.path.isdir(bureau):
            self.moniteur = Gio.File.new_for_path(bureau).monitor_directory(Gio.FileMonitorFlags.NONE, None)
            self.moniteur.connect("changed", lambda *_: self.recharger())
        Gtk.IconTheme.get_default().connect("changed", lambda *_: self.recharger())
        self.move(x0, y0)
        self.set_default_size(largeur, hauteur)
        self.show_all()
        self.move(x0, y0)
        self.resize(largeur, hauteur)

    # ── Contenu ──────────────────────────────────────────────────────
    def recharger(self):
        self.liste = elements()
        par_colonne = max(1, (hauteur - 2 * MARGE - 40) // CASE_H)
        for i, e in enumerate(self.liste):
            col, lig = divmod(i, par_colonne)
            e.rect = (MARGE + col * CASE_L, MARGE + lig * CASE_H, CASE_L, CASE_H)
        self.survole = self.choisi = None
        self.rendre()

    def rendre(self):
        """Dessine les icônes dans une image, puis découpe la fenêtre à leur forme."""
        img = cairo.ImageSurface(cairo.FORMAT_ARGB32, largeur, hauteur)
        cr = cairo.Context(img)
        theme = Gtk.IconTheme.get_default()
        for e in self.liste:
            rx, ry, rl, rh = e.rect
            if e is self.choisi or e is self.survole:
                cr.set_source_rgba(0.35, 0.75, 1.0, 0.55 if e is self.choisi else 0.35)
                cr.rectangle(rx + 4, ry + 2, rl - 8, rh - 4)
                cr.fill()
            info = theme.lookup_by_gicon(e.gicon, ICONE, Gtk.IconLookupFlags.FORCE_SIZE)
            if info is None:
                info = theme.lookup_icon("text-x-generic", ICONE, Gtk.IconLookupFlags.FORCE_SIZE)
            if info is not None:
                try:
                    Gdk.cairo_set_source_pixbuf(cr, info.load_icon(), rx + (rl - ICONE) / 2, ry + 6)
                    cr.paint()
                except GLib.Error:
                    pass
            # Nom : blanc cerné de noir (lisible sur tout fond), deux lignes au plus
            couche = PangoCairo.create_layout(cr)
            couche.set_font_description(Pango.FontDescription("Sans Bold 9"))
            couche.set_width((rl - 8) * Pango.SCALE)
            couche.set_alignment(Pango.Alignment.CENTER)
            couche.set_wrap(Pango.WrapMode.WORD_CHAR)
            couche.set_ellipsize(Pango.EllipsizeMode.END)
            couche.set_height(-2)
            couche.set_text(e.nom, -1)
            tx, ty = rx + 4, ry + 6 + ICONE + 6
            cr.move_to(tx, ty)
            PangoCairo.layout_path(cr, couche)
            cr.set_source_rgba(0, 0, 0, 0.9)
            cr.set_line_width(3)
            cr.stroke()
            cr.move_to(tx, ty)
            cr.set_source_rgb(1, 1, 1)
            PangoCairo.show_layout(cr, couche)
        img.flush()
        self.image = img
        fen = self.get_window()
        if fen is not None:
            # Forme de la fenêtre = pixels dessinés (icônes, noms, surbrillance)
            fen.shape_combine_region(Gdk.cairo_region_create_from_surface(img), 0, 0)
        self.queue_draw()

    def dessiner(self, _w, cr):
        cr.set_source_rgb(0.05, 0.12, 0.3)  # bord des icônes (fenêtre sans transparence)
        cr.paint()
        if self.image is not None:
            cr.set_source_surface(self.image, 0, 0)
            cr.paint()
        return True

    # ── Souris ───────────────────────────────────────────────────────
    def element_en(self, x, y):
        for e in self.liste:
            rx, ry, rl, rh = e.rect
            if rx <= x < rx + rl and ry <= y < ry + rh:
                return e
        return None

    def marquer(self, survole, choisi):
        if survole is not self.survole or choisi is not self.choisi:
            self.survole, self.choisi = survole, choisi
            self.rendre()

    def survol(self, _w, ev):
        self.marquer(self.element_en(ev.x, ev.y), self.choisi)

    def clic(self, _w, ev):
        e = self.element_en(ev.x, ev.y)
        self.marquer(self.survole, e)
        if e is not None and ev.type == Gdk.EventType.DOUBLE_BUTTON_PRESS and ev.button == 1:
            genre, cible = e.ouvrir
            contexte = Gdk.Display.get_default().get_app_launch_context()
            try:
                if genre == "app":
                    cible.launch([], contexte)
                else:
                    Gio.AppInfo.launch_default_for_uri(cible, contexte)
            except GLib.Error as err:
                print(f"icones-bureau : {err.message}", file=sys.stderr)
        return True


Bureau()
for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
    ajouter_signal(GLib.PRIORITY_DEFAULT, s, lambda *_: Gtk.main_quit() or False)
Gtk.main()
