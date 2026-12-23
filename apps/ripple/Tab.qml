import QtQuick
import QtWebEngine
import QtWebChannel
import Kit
import "js/Snip.js" as Snip
// One web page and everything that belongs to it
Item {
    id: t
    required property var win
    required property int key
    property string pending: ""                    // loaded when first shown
    property string savedTitle: ""
    property string savedIcon: ""
    property bool pinned: false
    property string group: ""                      // a colour; its name is in win.groupNames
    property bool hand: false                      // the group was chosen by hand: sorting by topic leaves it alone
    property bool active: false
    property int cut: 0                            // blocked on this page
    property string failure: ""
    property string failText: ""
    property var login: null                       // { user, pass } waiting to be saved
    property var accounts: []
    property var asking: null                      // permission request
    property var dialog: null
    property var auth: null
    property var article: null
    property bool reading: false
    property bool dev: false
    property bool popped: false
    property string hover: ""
    property var shot: null
    readonly property alias view: v
    // Google signs people in only in browsers it knows; one built on Qt's engine is turned away whatever it says about itself
    readonly property bool refused: host === "accounts.google.com" && /\/(signin\/rejected|deniedsigninrejected|disallowed_useragent)|[?&]error=disallowed_useragent/.test(url)
    readonly property string onward: {             // the page that wanted the sign-in
        const m = url.match(/[?&]continue=([^&]+)/);
        const c = m ? decodeURIComponent(m[1]) : "";
        return /^https:\/\/([a-z0-9-]+\.)*(google|youtube)\.com\//.test(c) ? c : "https://accounts.google.com/";
    }
    readonly property bool blank: String(v.url) === "" && !pending || String(v.url) === "about:blank" && !v.loading && !opened
    property bool opened: false                    // came from window.open()
    readonly property string url: pending || (String(v.url) === "about:blank" ? "" : String(v.url))
    readonly property string host: { const m = url.match(/^https?:\/\/([^\/?#:]+)/); return m ? m[1] : ""; }
    readonly property string origin: { const m = url.match(/^https?:\/\/[^\/?#]+/); return m ? m[0] : ""; }
    readonly property string title: blank ? "Start Page" : pending ? savedTitle || pending : v.title && v.title !== "about:blank" ? v.title : savedTitle || host || url
    readonly property string icon: pending ? savedIcon : String(v.icon)
    readonly property bool secure: (url.startsWith("https://") || /^http:\/\/(localhost|127\.0\.0\.1)[:\/]/.test(url)) && !badCert
    property bool badCert: false
    readonly property int half: win.halves ? win.pair.indexOf(key) : -1      // 0 left, 1 right, -1 not in the split
    readonly property bool shown: active || half >= 0
    x: half === 1 ? Math.round(parent.width * win.cutAt) + 3 : 0
    width: half === 0 ? Math.round(parent.width * win.cutAt) - 3 : parent.width - x
    height: parent.height
    visible: shown
    Rectangle { visible: t.half >= 0 && t.active; anchors { left: parent.left; right: parent.right; top: parent.top } height: 2; z: 9; color: Theme.accent }
    function nap() { if (shown || pending || popped || dev || v.recentlyAudible || blank || v.lifecycleState === WebEngineView.LifecycleState.Discarded) return false; v.lifecycleState = WebEngineView.LifecycleState.Discarded; return true; }
    // hide an element for good, on this site
    readonly property bool zapped: { Rip.zapCount; return !!host && (Rip.zaps(host)).length > 0; }
    function zap() { v.runJavaScript(Snip.zap, WebEngineScript.ApplicationWorld); win.toast("Click what you want gone. Esc cancels."); v.forceActiveFocus(); }
    function unzap() { Rip.unzap(host); reload(false); }
    onShownChanged: { if (shown) { sleep.stop(); if (v.lifecycleState !== WebEngineView.LifecycleState.Active) v.lifecycleState = WebEngineView.LifecycleState.Active; wake(); } else { sleep.restart(); snap(); } }
    function wake() { if (pending) { const p = pending; pending = ""; v.url = p; } }
    function go(u) { failure = ""; reading = false; pending = ""; v.url = u; v.forceActiveFocus(); }
    function reload(hard) { failure = ""; hard ? v.reloadAndBypassCache() : v.reload(); }
    function snap() { if (!blank && width > 10 && !popped) v.grabToImage(r => t.shot = r, Qt.size(480, Math.round(480 * height / width))); }
    function read() {
        if (reading) { reading = false; return; }
        v.runJavaScript(Snip.reader, WebEngineScript.ApplicationWorld, d => { if (!d) return win.toast("There’s no article to read on this page."); article = d; reading = true; });
    }
    function pop() {
        if (popped) { popped = false; v.runJavaScript(Snip.unpopVideo); return; }
        v.runJavaScript(Snip.popVideo, WebEngineScript.ApplicationWorld, r => { if (!r) return win.toast("There’s no video on this page."); pip.ratio = r; popped = true; });
    }
    function fill(a) { v.runJavaScript(Snip.fill(a.user, a.pass), WebEngineScript.ApplicationWorld); accounts = []; }
    Timer { id: sleep; interval: 480000; onTriggered: if (!t.active && !t.pinned && !t.popped && !v.recentlyAudible && !t.dev) v.lifecycleState = v.recommendedState === WebEngineView.LifecycleState.Active ? WebEngineView.LifecycleState.Active : v.recommendedState; }
    Connections { target: Rip; function onBlocked(page) { if (t.host && Rip.site(String(page).replace(/^[a-z]+:\/\/([^\/:]+).*/, "$1")) === Rip.site(t.host)) t.cut++; } }
    QtObject {
        id: bridge
        WebChannel.id: "rip"
        function names(l) { return l.length ? Rip.hide(t.host, l) : Rip.zaps(t.host).concat(Rip.hide(t.host, l)); }
        function zapped(sel) { if (t.host && sel) { Rip.zap(t.host, sel); t.win.toast("Hidden on " + t.host + ". “Show Hidden Things Again” in ⌃K brings it back."); } }
        function hasLogin() { if (!t.win.secret && t.origin) Rip.passwords(t.origin, l => t.accounts = l); }
        function login(user, pass) { if (!t.win.secret && t.win.app.cfg.savePasswords && t.origin && pass) t.login = { user, pass, origin: t.origin, ready: false }; }
    }
    WebChannel { id: channel; registeredObjects: [bridge] }
    Item {
        id: slot
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: devs.top }
        WebEngineView {
            id: v
            parent: t.popped ? pip.contentItem : slot
            anchors.fill: parent
            onActiveFocusChanged: if (activeFocus && !t.active && t.half >= 0) t.win.show(t.key)
            visible: t.popped || !t.blank && !t.failure
            profile: t.win.secret ? Rip.secret : Rip.profile
            backgroundColor: Theme.dark && loading && loadProgress < 30 ? "#1c1c1e" : "#ffffff"
            webChannel: channel
            webChannelWorld: WebEngineScript.ApplicationWorld
            zoomFactor: 1
            settings { errorPageEnabled: false; pluginsEnabled: true; pdfViewerEnabled: true; fullScreenSupportEnabled: true; scrollAnimatorEnabled: !Theme.still; screenCaptureEnabled: true; focusOnNavigationEnabled: true; dnsPrefetchEnabled: true; javascriptCanAccessClipboard: true; playbackRequiresUserGesture: !t.win.app.cfg.autoplay; javascriptEnabled: t.win.app.cfg.js; forceDarkMode: Theme.dark && t.win.app.cfg.forceDark; webRTCPublicInterfacesOnly: true; touchIconsEnabled: false }
            Connections { target: Rip; function onExtensionsChanged() { v.loadScripts(); } }
            Component.onCompleted: v.loadScripts()
            function loadScripts() { userScripts.collection = [{ name: "channel", sourceUrl: "qrc:///qtwebchannel/qwebchannel.js", injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.ApplicationWorld }, { name: "ripple", sourceUrl: "qrc:/qt/qml/Ripple/js/content.js", injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.ApplicationWorld }].concat(Rip.scripts()); }
            onLoadingChanged: i => {
                if (i.status === WebEngineView.LoadStartedStatus) { t.cut = 0; t.failure = ""; t.accounts = []; t.badCert = false; t.reading = false; t.article = null; }
                else if (i.status === WebEngineView.LoadSucceededStatus) {
                    if (!t.win.secret) Rip.visit(url, title, icon);
                    if (t.login) t.login = Object.assign({}, t.login, { ready: true });
                    const z = t.win.app.cfg.zooms[t.host] ?? t.win.app.cfg.zoom; if (Math.abs(zoomFactor - z) > 0.01) zoomFactor = z;
                    t.win.save();
                } else if (i.status === WebEngineView.LoadFailedStatus && i.errorCode !== -3) { t.failure = i.errorDomain === WebEngineView.HttpStatusCodeDomain ? "" : String(i.url); t.failText = i.errorString; }
            }
            onIconChanged: if (!t.win.secret && String(icon)) Rip.visit(url, title, icon)
            onUrlChanged: { if (t.host && zoomFactor === 1 && t.win.app.cfg.zooms[t.host]) zoomFactor = t.win.app.cfg.zooms[t.host]; t.win.save(); }
            onTitleChanged: { t.win.save(); t.win.sortSoon(); }
            onLinkHovered: u => t.hover = String(u)
            onNewWindowRequested: r => {
                if (!r.userInitiated || Rip.blocksPopup(r.requestedUrl, url)) { t.win.toast("Blocked a pop-up from " + (t.host || "this page")); return; }
                const n = t.win.add("", { bg: r.destination === WebEngineNewWindowRequest.InNewBackgroundTab, after: t.key, opened: true });
                r.openIn(n.view);
            }
            onWindowCloseRequested: t.win.closeKey(t.key)
            onFullScreenRequested: r => { t.win.immerse(r.toggleOn, t.host); r.accept(); }
            onPermissionRequested: p => t.asking = p
            onDesktopMediaRequested: r => { if (r.screensModel.rowCount() > 0) r.selectScreen(r.screensModel.index(0, 0)); else r.cancel(); }
            onJavaScriptDialogRequested: r => { r.accepted = true; t.dialog = r; }
            onAuthenticationDialogRequested: r => { r.accepted = true; t.auth = r; }
            onCertificateError: e => { e.defer(); if (!e.isMainFrame || !e.overridable) { e.rejectCertificate(); t.badCert = e.isMainFrame; return; } t.dialog = { cert: e, message: e.description, type: "cert" }; }
            onRenderProcessTerminated: (s, c) => { if (s !== WebEngineView.NormalTerminationStatus) { t.failure = String(url); t.failText = "This page stopped working and was closed."; } }
            onFindTextFinished: r => { t.win.found = r.numberOfMatches; t.win.foundAt = r.activeMatch; }
            onPrintRequested: t.win.printPage()
            onPdfPrintingFinished: (path, ok) => t.win.printed(path, ok)
            onContextMenuRequested: r => { r.accepted = true; t.win.context(t, r); }
        }
        // the page moved into its own little window
        Column { anchors.centerIn: parent; visible: t.popped; spacing: 12; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "picture_in_picture_alt"; size: 48; color: Theme.text3 } Txt { text: "The video is playing in a floating window"; color: Theme.text2 } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Bring It Back"; onClicked: t.pop() } }
        Window {
            id: pip
            property real ratio: 16 / 9
            visible: t.popped; title: "Ripple Picture in Picture"; color: "black"; flags: Qt.Window | Qt.FramelessWindowHint
            width: 480; height: Math.round(480 / ratio)
            onClosing: if (t.popped) t.pop()
            HoverHandler { id: ph }
            Row { z: 5; anchors { right: parent.right; top: parent.top; margins: 8 } spacing: 6; opacity: ph.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 150 } }
                Repeater { model: [["open_with", () => pip.startSystemMove()], ["close", () => t.pop()]]; Rectangle { required property var modelData; width: 28; height: 28; radius: 14; color: Qt.rgba(0, 0, 0, 0.6); Sym { anchors.centerIn: parent; text: parent.modelData[0]; size: 17; color: "white" } MouseArea { anchors.fill: parent; onPressed: if (parent.modelData[0] === "open_with") parent.modelData[1](); onClicked: if (parent.modelData[0] !== "open_with") parent.modelData[1]() } } } }
        }
        Loader { anchors.fill: parent; active: t.reading; sourceComponent: WebEngineView { profile: v.profile; backgroundColor: Theme.dark ? "#1b1b1e" : "#fbfbf9"; settings.javascriptEnabled: false; onContextMenuRequested: r => { r.accepted = true; const p = mapToItem(null, r.position.x, r.position.y), s = r.selectedText; t.win.menu.show([{ text: "Copy", icon: "content_copy", enabled: !!s, action: () => Os.copyText(s) }, { sep: true }, { text: "Larger Text", icon: "text_increase", action: () => t.win.cfg.put("readerSize", Math.min(30, t.win.cfg.readerSize + 2)) }, { text: "Smaller Text", icon: "text_decrease", action: () => t.win.cfg.put("readerSize", Math.max(12, t.win.cfg.readerSize - 2)) }, { text: "Serif Font", checked: t.win.cfg.readerSerif, action: () => t.win.cfg.put("readerSerif", !t.win.cfg.readerSerif) }, { sep: true }, { text: "Leave Reader", icon: "close", action: () => t.read() }], p.x, p.y, 1, 1); }
            readonly property string html: Snip.page(t.article, Theme.dark, t.win.app.cfg.readerSize, t.win.app.cfg.readerSerif); onHtmlChanged: loadHtml(html); Component.onCompleted: loadHtml(html)
            onNavigationRequested: r => { if (r.navigationType === WebEngineNavigationRequest.LinkClickedNavigation) { r.reject(); t.go(r.url); } } } }
        Loader { anchors.fill: parent; active: t.blank && t.active; sourceComponent: Start { win: t.win; tab: t } }
        Rectangle {
            visible: t.refused
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
            width: Math.min(560, parent.width - 40); height: rc.implicitHeight + 32; radius: 18; color: Theme.sheet
            border.width: 1; border.color: Theme.separator
            Row {
                id: rc
                x: 18; y: 16; width: parent.width - 36; spacing: 14
                Sym { text: "info"; size: 26; fill: 1; color: Theme.accent }
                Column {
                    width: parent.width - 40; spacing: 10
                    Txt { width: parent.width; text: "Google doesn’t allow signing in here"; font.weight: Font.Bold; font.pixelSize: 15 }
                    Txt { width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.text2; text: "It only accepts browsers it knows, and Ripple isn’t one of them. Your password is not the problem. Continue in Firefox, where you can sign in." }
                    Btn { text: "Continue in Firefox"; primary: true; onClicked: Os.run("firefox", [t.onward]) }
                }
            }
        }
        Column {
            visible: !!t.failure; anchors.centerIn: parent; width: Math.min(420, parent.width - 60); spacing: 12
            Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "cloud_off"; size: 60; color: Theme.text3 }
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Can’t open this page"; font.pixelSize: 20; font.weight: Font.Bold }
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.text2; text: t.failure.replace(/^https?:\/\//, "").slice(0, 80) + "\n" + ({ "net::ERR_NAME_NOT_RESOLVED": "There’s no website at this address. Check the spelling.", "net::ERR_INTERNET_DISCONNECTED": "This PC isn’t connected to the internet.", "net::ERR_CONNECTION_REFUSED": "The website refused the connection.", "net::ERR_CONNECTION_TIMED_OUT": "The website took too long to answer." }[t.failText] ?? t.failText) }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8; Btn { text: "Try Again"; primary: true; onClicked: { const f = t.failure; t.failure = ""; v.url = f; v.reload(); } } Btn { visible: Rip.httpsOnly && t.failure.startsWith("https://"); text: "Use Unencrypted HTTP"; onClicked: { const f = t.failure.replace(/^https/, "http"); Rip.allowHttp(t.failure.replace(/^https:\/\/([^\/:]+).*/, "$1")); t.go(f); } } }
        }
        Rectangle { visible: t.hover !== "" && !t.blank; anchors { left: parent.left; bottom: parent.bottom; margins: 8 } width: Math.min(ht.implicitWidth, parent.width * 0.6); height: 22; radius: 6; color: Theme.dark ? "#ee2c2c30" : "#eef4f4f6"; border.width: 1; border.color: Theme.separator; Txt { id: ht; anchors.fill: parent; leftPadding: 8; rightPadding: 8; text: t.hover; font.pixelSize: 11; elide: Text.ElideMiddle } }
    }
    Rectangle { id: devs; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: t.dev ? Math.round(parent.height * 0.42) : 0; visible: t.dev; color: Theme.sheet; Loader { anchors.fill: parent; anchors.topMargin: 1; active: t.dev; sourceComponent: WebEngineView { inspectedView: v; onWindowCloseRequested: t.dev = false } } }
}
