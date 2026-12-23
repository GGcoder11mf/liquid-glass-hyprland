pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification daemon. `all` = Notification Center history (newest first); `banners` = on screen now.
Singleton {
    id: root

    property list<QtObject> all: []
    readonly property list<QtObject> banners: all.filter(n => n.banner)
    readonly property int count: all.length

    // history grouped by app, newest group first: [{ app, icon, items: [...] }]
    readonly property var groups: {
        const map = new Map();
        for (const n of all) {
            const k = n.appName || "Notification";
            if (!map.has(k)) map.set(k, { app: k, icon: n.appIcon, items: [] });
            map.get(k).items.push(n);
        }
        return [...map.values()];
    }

    function clear(): void {
        for (const n of all.slice()) n.notification?.dismiss();
        all = [];
    }
    function clearApp(app: string): void {
        for (const n of all.filter(x => (x.appName || "Notification") === app)) n.notification?.dismiss();
    }
    function remove(n: QtObject): void { all = all.filter(x => x !== n); }
    function dismiss(n: QtObject): void { n.notification?.dismiss(); remove(n); }

    function ago(d: date): string {
        const s = (Date.now() - d.getTime()) / 1000;
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + "m ago";
        if (s < 86400) return Math.floor(s / 3600) + "h ago";
        return Qt.formatDate(d, "d MMM");
    }

    component Entry: QtObject {
        id: entry
        property var notification: null     // null for test entries
        property bool banner: true
        property real height: 72
        readonly property date time: new Date()
        property string appName: notification?.appName ?? ""
        property string appIcon: notification?.appIcon ?? ""
        property string summary: notification?.summary ?? ""
        property string body: notification?.body ?? ""
        property string image: notification?.image ?? ""
        property bool critical: (notification?.urgency ?? 1) === NotificationUrgency.Critical
        property var actions: notification?.actions ?? []
        readonly property int timeout: critical ? 0 : (notification?.expireTimeout > 0 ? Math.max(3000, notification.expireTimeout) : Prefs.bannerSeconds * 1000)

        function invoke(): void {
            const def = actions.find(a => a.identifier === "default") ?? null;
            if (def) def.invoke();
            banner = false;
        }
        property Connections conn: Connections {
            target: entry.notification
            function onClosed(): void { root.remove(entry); }
        }
    }
    Component { id: entryComp; Entry {} }

    function test(app: string, title: string, body: string): void {
        const e = entryComp.createObject(root, { appName: app, summary: title, body: body, appIcon: app.toLowerCase() });
        root.all = [e, ...root.all];
    }
    // testing without D-Bus: ipc call notifs test "App" "Title" "Body"
    IpcHandler {
        target: "notifs"
        function test(app: string, title: string, body: string): void { root.test(app, title, body); }
        function clear(): void { root.clear(); }
    }

    NotificationServer {
        keepOnReload: false
        actionsSupported: true
        actionIconsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            const e = entryComp.createObject(root, { notification: n });
            const who = n.appName || n.desktopEntry || "";
            ScreenTime.note(who);
            if (who && !Prefs.notifApps.includes(who)) Prefs.notifApps = [who, ...Prefs.notifApps].slice(0, 60);
            e.banner = e.critical || Focus.lets(n.appName ?? "", n.desktopEntry ?? "");
            if (!e.banner) Focus.missed++;
            root.all = [e, ...root.all].slice(0, 100);
        }
    }
}
