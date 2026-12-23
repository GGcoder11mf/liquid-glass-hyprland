#!/usr/bin/env python3
"""pick.py TITLE [MIME...]: the desktop's file picker (Files, through the portal); prints the chosen path."""
import sys, gi
from gi.repository import Gio, GLib
b = Gio.bus_get_sync(Gio.BusType.SESSION); loop = GLib.MainLoop(); tok = 'rice%d' % GLib.random_int()
def got(c, s, path, i, sig, p):
    code, r = p.unpack()
    if code == 0 and r.get('uris'): print(GLib.filename_from_uri(r['uris'][0])[0])
    loop.quit()
path = '/org/freedesktop/portal/desktop/request/%s/%s' % (b.get_unique_name()[1:].replace('.', '_'), tok)
b.signal_subscribe('org.freedesktop.portal.Desktop', 'org.freedesktop.portal.Request', 'Response', path, None, 0, got)
o = {'handle_token': GLib.Variant('s', tok)}
if sys.argv[2:]: o['filters'] = GLib.Variant('a(sa(us))', [('Pictures' if 'image' in sys.argv[2] else 'Files', [(1, m) for m in sys.argv[2:]])])
b.call_sync('org.freedesktop.portal.Desktop', '/org/freedesktop/portal/desktop', 'org.freedesktop.portal.FileChooser', 'OpenFile', GLib.Variant('(ssa{sv})', ('', sys.argv[1], o)), None, 0, -1)
loop.run()
