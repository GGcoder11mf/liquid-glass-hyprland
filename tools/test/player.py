# fake media player for the test session
import sys
from gi.repository import Gio, GLib
X='''<node><interface name="org.mpris.MediaPlayer2"><property name="Identity" type="s" access="read"/><property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/><property name="HasTrackList" type="b" access="read"/><property name="DesktopEntry" type="s" access="read"/><property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/></interface>
<interface name="org.mpris.MediaPlayer2.Player"><method name="PlayPause"/><method name="Play"/><method name="Pause"/><method name="Next"/><method name="Previous"/><property name="PlaybackStatus" type="s" access="read"/><property name="Metadata" type="a{sv}" access="read"/><property name="Position" type="x" access="read"/><property name="Rate" type="d" access="read"/><property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/><property name="Volume" type="d" access="read"/><property name="CanControl" type="b" access="read"/><property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/><property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/><property name="CanSeek" type="b" access="read"/></interface></node>'''
V=GLib.Variant; st=['Playing']; art=sys.argv[1]
meta=V('a{sv}',{'mpris:trackid':V('o','/t/1'),'mpris:length':V('x',215000000),'mpris:artUrl':V('s','file://'+art),'xesam:title':V('s','Liquid Hills'),'xesam:artist':V('as',['Glass Dunes'])})
P=lambda:{'Identity':V('s','Player'),'CanQuit':V('b',0),'CanRaise':V('b',0),'HasTrackList':V('b',0),'DesktopEntry':V('s',''),'SupportedUriSchemes':V('as',[]),'SupportedMimeTypes':V('as',[]),'PlaybackStatus':V('s',st[0]),'Metadata':meta,'Position':V('x',72000000),'Rate':V('d',1),'MinimumRate':V('d',1),'MaximumRate':V('d',1),'Volume':V('d',1),**{k:V('b',1) for k in('CanControl','CanPlay','CanPause','CanGoNext','CanGoPrevious','CanSeek')}}
def call(c,s,p,i,m,a,inv):
    if m=='PlayPause': st[0]='Paused' if st[0]=='Playing' else 'Playing'; c.emit_signal(None,p,'org.freedesktop.DBus.Properties','PropertiesChanged',V('(sa{sv}as)',(i,{'PlaybackStatus':V('s',st[0])},[])))
    inv.return_value(None)
def acq(c,n):
    for i in Gio.DBusNodeInfo.new_for_xml(X).interfaces: c.register_object('/org/mpris/MediaPlayer2',i,call,lambda c,s,p,i,k:P()[k],None)
Gio.bus_own_name(Gio.BusType.SESSION,'org.mpris.MediaPlayer2.test',0,acq,None,None); GLib.MainLoop().run()
