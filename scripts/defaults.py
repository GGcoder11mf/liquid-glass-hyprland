#!/usr/bin/env python3
"""Which app opens what (System Settings › Default Apps). It is the desktop-wide list every program uses (~/.config/mimeapps.list).
  defaults.py list            [{id, name, icon, now, apps: [{id, name}]}]
  defaults.py set KIND APP    all types of that kind which the app can open
  defaults.py own             this desktop's own apps for everything they can open"""
import json, sys, gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio
# kind: name, symbol, the type asked for, which types belong to it, this desktop's own app
KINDS = {
    'web':     ('Web browser', 'public', 'x-scheme-handler/https', ('x-scheme-handler/http', 'x-scheme-handler/https', 'text/html', 'application/xhtml+xml'), 'rice.ripple.desktop'),
    'mail':    ('Mail', 'mail', 'x-scheme-handler/mailto', ('x-scheme-handler/mailto', 'message/rfc822'), None),
    'files':   ('Folders', 'folder', 'inode/directory', ('inode/directory',), 'rice.cove.desktop'),
    'text':    ('Text', 'description', 'text/plain', ('text/', 'application/json', 'application/xml', 'application/x-shellscript', 'application/toml', 'application/x-yaml'), 'rice.textedit.desktop'),
    'picture': ('Pictures', 'image', 'image/png', ('image/',), 'rice.preview.desktop'),
    'pdf':     ('PDF documents', 'picture_as_pdf', 'application/pdf', ('application/pdf',), 'rice.preview.desktop'),
    'video':   ('Videos', 'movie', 'video/mp4', ('video/',), 'rice.player.desktop'),
    'music':   ('Music', 'music_note', 'audio/mpeg', ('audio/',), 'rice.player.desktop'),
    'archive': ('Archives', 'folder_zip', 'application/zip', ('application/zip', 'application/x-tar', 'application/x-7z-compressed', 'application/x-rar', 'application/vnd.rar', 'application/gzip', 'application/x-compressed-tar', 'application/x-xz-compressed-tar', 'application/x-bzip-compressed-tar', 'application/zstd', 'application/x-zstd-compressed-tar'), None),
    'calendar': ('Calendars', 'calendar_month', 'text/calendar', ('text/calendar',), 'rice.calendar.desktop') }
def belongs(k, t): return any(t.startswith(p) if p.endswith('/') else t == p for p in KINDS[k][3]) and not (k == 'text' and t in ('text/html', 'text/calendar'))
def choose(k, app):
    a = Gio.DesktopAppInfo.new(app)
    if not a: sys.exit('no such app')
    types = [t for t in a.get_supported_types() or [] if belongs(k, t)]
    if KINDS[k][2] not in types: types.append(KINDS[k][2])
    for t in types: a.set_as_default_for_type(t)
a = sys.argv[1:]
if a == ['list']:
    out = []
    for k, (name, icon, t, _, own) in KINDS.items():
        d = Gio.AppInfo.get_default_for_type(t, False); l = {x.get_id(): x.get_display_name() for x in Gio.AppInfo.get_all_for_type(t) if x.should_show() or (d and x.get_id() == d.get_id())}
        if d: l.setdefault(d.get_id(), d.get_display_name())
        out.append(dict(id=k, name=name, icon=icon, now=d.get_id() if d else '', apps=[dict(id=i, name=n) for i, n in sorted(l.items(), key=lambda x: x[1].lower())]))
    print(json.dumps(out, ensure_ascii=False))
elif len(a) == 3 and a[0] == 'set' and a[1] in KINDS: choose(a[1], a[2])
elif a == ['own']:
    for k, v in KINDS.items():
        if v[4] and k != 'web': choose(k, v[4])
else: sys.exit(__doc__)
