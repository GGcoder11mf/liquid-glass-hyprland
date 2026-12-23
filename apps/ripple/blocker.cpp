#include "blocker.h"
QString siteOf(const QString& h) {
    if (h.isEmpty() || h[0].isDigit() || h.contains(':')) return h;
    const auto p = h.split('.');
    if (p.size() <= 2) return h;
    static const QSet<QString> second{"co", "com", "net", "org", "gov", "edu", "ac", "gob", "nic", "ne", "or", "go"};
    return p.mid(p.size() - (p.last().size() == 2 && second.contains(p[p.size() - 2]) ? 3 : 2)).join('.');
}
static bool isTok(char c) { return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '%'; }
static bool isSep(char c) { return !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '.' || c == '%'); }
// pattern piece at position; '^' stands for a separator or the end
static bool at(const QByteArray& u, int i, const QByteArray& p) {
    for (int k = 0; k < p.size(); k++, i++) {
        if (p[k] == '^') { if (i == u.size()) return k == p.size() - 1; if (!isSep(u[i])) return false; }
        else if (i >= u.size() || u[i] != p[k]) return false;
    }
    return true;
}
static int find(const QByteArray& u, int from, const QByteArray& p) { for (int i = from; i <= u.size(); i++) if (at(u, i, p)) return i; return -1; }
static bool inDomains(const QString& site, const QStringList& l) { for (const auto& d : l) if (site == d || site.endsWith("." + d)) return true; return false; }
bool Blocker::test(const Rule& r, const QByteArray& u, int hs, int he, const QString& site, int type, bool third) {
    if (!(r.types & type) || (r.third == 1 && !third) || (r.third == -1 && third)) return false;
    if (!r.in.isEmpty() && !inDomains(site, r.in)) return false;
    if (!r.notIn.isEmpty() && inDomains(site, r.notIn)) return false;
    if (r.parts.isEmpty()) return true;
    const auto rest = [&](int pos) {
        for (int i = 1; i < r.parts.size(); i++) { const int f = find(u, pos, r.parts[i]); if (f < 0) return false; pos = f + r.parts[i].size(); }
        return !r.end || pos >= u.size();
    };
    const auto& p = r.parts[0];
    if (r.domain) { for (int i = hs; i >= 0 && i < he; i = u.indexOf('.', i) + 1) { if (at(u, i, p) && rest(i + p.size())) return true; if (u.indexOf('.', i) < 0 || u.indexOf('.', i) >= he) break; } return false; }
    if (r.start) return at(u, 0, p) && rest(p.size());
    for (int i = find(u, 0, p); i >= 0; i = find(u, i + 1, p)) { if (rest(i + p.size())) return true; if (r.parts.size() > 1 || !r.end) return false; }
    return false;
}
bool Blocker::any(const Index& x, const QByteArray& u, const QByteArray& host, int hs, int he, const QString& site, int type, bool third) {
    if (type != Popup) for (int i = 0; i >= 0;) { if (x.hosts.contains(host.mid(i))) return true; const int d = host.indexOf('.', i); i = d < 0 ? -1 : d + 1; }
    for (int i = 0; i < u.size();) {
        if (!isTok(u[i])) { i++; continue; }
        int j = i;
        while (j < u.size() && isTok(u[j])) j++;
        if (j - i > 2) if (const auto it = x.byToken.constFind(u.mid(i, j - i)); it != x.byToken.cend()) for (const auto& r : *it) if (test(r, u, hs, he, site, type, third)) return true;
        i = j;
    }
    for (const auto& r : x.rest) if (test(r, u, hs, he, site, type, third)) return true;
    return false;
}
bool Blocker::match(const QByteArray& url0, const QString& host, const QString& site, int type) const {
    QReadLocker l(&lock);
    const auto d = data;
    if (!d || off.contains(siteOf(site))) return false;
    l.unlock();
    const QByteArray u = url0.toLower(), h = host.toLower().toLatin1();
    const int hs = u.indexOf("://") + 3, he = hs + h.size();
    const bool third = siteOf(host) != siteOf(site);
    if (any(d->important, u, h, hs, he, site, type, third)) return true;
    return any(d->block, u, h, hs, he, site, type, third) && !any(d->allow, u, h, hs, he, site, type, third);
}
void Blocker::add(Data& d, const QByteArray& raw) {
    QByteArray s = raw.trimmed();
    if (s.isEmpty() || s[0] == '!' || s[0] == '[') return;
    // element hiding
    const int hash = s.indexOf('#');
    if (hash >= 0 && hash + 1 < s.size() && (s[hash + 1] == '#' || s[hash + 1] == '@' || s[hash + 1] == '?' || s[hash + 1] == '$')) {
        const bool no = s.mid(hash, 4) == "#@#" + s.mid(hash + 3, 1) || s.mid(hash, 3) == "#@#";
        if (s.mid(hash, 2) != "##" && !no) return;                 // procedural and snippet rules need a full extension
        const QByteArray sel = s.mid(hash + (no ? 3 : 2));
        if (sel.isEmpty() || sel.startsWith("+js") || sel.startsWith('^') || sel.contains(":-abp-") || sel.contains(":has-text") || sel.contains(":upward") || sel.contains(":style(") || sel.contains(":remove(") || sel.contains('{')) return;
        if (hash == 0) {
            if (no) { d.never << sel; return; }
            // filed under the first class or id it needs; attribute-only ones apply everywhere
            int i = 0, depth = 0;
            for (; i < sel.size(); i++) { if (sel[i] == '[' || sel[i] == '(') depth++; else if (sel[i] == ']' || sel[i] == ')') depth--; else if (!depth && (sel[i] == '.' || sel[i] == '#')) break; }
            int j = i + 1;
            while (j < sel.size() && (isalnum(uchar(sel[j])) || sel[j] == '-' || sel[j] == '_')) j++;
            if (i < sel.size() && j > i + 1 && !sel.contains(',')) d.generic[sel.mid(i, j - i)] << QString::fromUtf8(sel); else d.always << QString::fromUtf8(sel);
            return;
        }
        for (const auto& x : s.left(hash).split(',')) { if (x.startsWith('~')) d.siteOff[QString::fromLatin1(x.mid(1))] << QString::fromUtf8(sel); else (no ? d.siteOff : d.site)[QString::fromLatin1(x)] << QString::fromUtf8(sel); }
        return;
    }
    if (hash >= 0 && s.startsWith("0.0.0.0")) s = s.left(hash).trimmed();
    if (s.startsWith("0.0.0.0 ") || s.startsWith("127.0.0.1 ")) { d.block.hosts << s.mid(s.indexOf(' ') + 1).trimmed(); return; }
    const bool allow = s.startsWith("@@");
    if (allow) s = s.mid(2);
    Rule r;
    bool important = false;
    const int dollar = s.lastIndexOf('$');
    if (dollar >= 0 && !s.endsWith('/') && dollar + 1 < s.size() && s[dollar + 1] != '/') {
        int on = 0, notT = 0;
        for (QByteArray o : s.mid(dollar + 1).split(',')) {
            const bool neg = o.startsWith('~');
            if (neg) o = o.mid(1);
            int t = 0;
            if (o == "script") t = Script; else if (o == "image") t = Image; else if (o == "stylesheet" || o == "css") t = Css; else if (o == "xmlhttprequest" || o == "xhr") t = Xhr; else if (o == "subdocument" || o == "frame") t = Frame; else if (o == "media") t = Media; else if (o == "font") t = Font; else if (o == "ping") t = Ping; else if (o == "websocket") t = Socket; else if (o == "object") t = Object; else if (o == "other") t = Other; else if (o == "popup") t = Popup;
            if (t) (neg ? notT : on) |= t;
            else if (o == "third-party" || o == "3p") r.third = neg ? -1 : 1;
            else if (o == "first-party" || o == "1p") r.third = neg ? 1 : -1;
            else if (o == "match-case" || o == "all") ;
            else if (o == "important") important = true;
            else if (o.startsWith("domain=")) { for (const auto& x : o.mid(7).split('|')) (x.startsWith('~') ? r.notIn : r.in) << QString::fromLatin1(x.startsWith('~') ? x.mid(1) : x); }
            else return;                                           // csp, redirect, document… : not safe to approximate
        }
        r.types = on ? on : (All & ~notT);
        s = s.left(dollar);
    }
    s = s.toLower();
    if (s.size() > 1 && s.startsWith('/') && s.endsWith('/')) return;   // regular expressions: rare and slow
    if (s.startsWith("||")) { r.domain = true; s = s.mid(2); } else if (s.startsWith('|')) { r.start = true; s = s.mid(1); }
    if (s.endsWith('|')) { r.end = true; s.chop(1); }
    Index& x = allow ? d.allow : important ? d.important : d.block;
    if (r.domain && s.endsWith('^') && !s.contains('/') && !s.contains('*') && s.count('^') == 1 && r.types == All && !r.third && r.in.isEmpty() && r.notIn.isEmpty()) { x.hosts << s.chopped(1); return; }
    if (s.startsWith('*')) { r.start = r.domain = false; }
    if (s.endsWith('*')) r.end = false;
    for (const auto& p : s.split('*')) if (!p.isEmpty()) r.parts << p;
    if (r.parts.isEmpty() && r.in.isEmpty()) return;
    // index by the longest word that must appear whole in the address
    QByteArray best;
    for (int k = 0; k < r.parts.size(); k++) {
        const auto& p = r.parts[k];
        for (int i = 0; i < p.size();) {
            if (!isTok(p[i])) { i++; continue; }
            int j = i;
            while (j < p.size() && isTok(p[j])) j++;
            const bool left = i > 0 || (k == 0 && (r.domain || r.start)), right = j < p.size() || (k == r.parts.size() - 1 && r.end);
            const QByteArray w = p.mid(i, j - i);
            if (left && right && w.size() > 2 && w.size() > best.size() && w != "https" && w != "http" && w != "com" && w != "www") best = w;
            i = j;
        }
    }
    if (best.isEmpty()) x.rest << r; else x.byToken[best] << r;
}
int Blocker::parse(const QVector<QByteArray>& lists) {
    auto d = std::make_shared<Data>();
    int n = 0;
    for (const auto& l : lists) for (const auto& s : l.split('\n')) { add(*d, s); n++; }
    QWriteLocker w(&lock);
    data = d;
    return n;
}
QStringList Blocker::hide(const QString& host, const QStringList& names) const {
    QReadLocker l(&lock);
    const auto d = data;
    if (!d || !enabled || off.contains(siteOf(host))) return {};
    l.unlock();
    QStringList out;
    QSet<QString> no;
    for (QString h = host; !h.isEmpty(); h = h.contains('.') ? h.section('.', 1) : QString()) { out << d->site.value(h); for (const auto& s : d->siteOff.value(h)) no << s; }
    for (const auto& n : names) out << d->generic.value(n.toUtf8());
    if (names.isEmpty()) out << d->always;
    out.removeIf([&](const QString& s) { return no.contains(s) || d->never.contains(s.toUtf8()); });
    return out;
}
void Blocker::interceptRequest(QWebEngineUrlRequestInfo& i) {
    if (gpc) i.setHttpHeader("Sec-GPC", "1");
    if (google(i.requestUrl().host())) {
        i.setHttpHeader("User-Agent", firefox());
        for (const char* h : {"Sec-CH-UA", "Sec-CH-UA-Mobile", "Sec-CH-UA-Platform", "Sec-CH-UA-Full-Version-List", "Sec-CH-UA-Full-Version", "Sec-CH-UA-Arch", "Sec-CH-UA-Bitness", "Sec-CH-UA-Model", "Sec-CH-UA-Platform-Version", "Sec-CH-UA-WoW64", "Sec-CH-UA-Form-Factors"})
            i.setHttpHeader(h, "");                                            // Firefox has none
    }
    const auto t = i.resourceType();
    const QUrl u = i.requestUrl();
    using I = QWebEngineUrlRequestInfo;
    if (t == I::ResourceTypeMainFrame || t == I::ResourceTypeNavigationPreloadMainFrame) {
        const auto okay = [&] { QReadLocker l(&lock); return http.contains(u.host()); };
        if (httpsOnly && u.scheme() == "http" && !okay() && u.host() != "localhost" && !u.host().startsWith("127.") && !u.host().startsWith("192.168.") && !u.host().startsWith("10.") && u.host().contains('.')) { QUrl s = u; s.setScheme("https"); if (u.port() == 80) s.setPort(-1); i.redirect(s); }
        return;
    }
    if (!enabled || (u.scheme() != "http" && u.scheme() != "https" && u.scheme() != "ws" && u.scheme() != "wss")) return;
    int k = Other;
    switch (t) {
        case I::ResourceTypeSubFrame: case I::ResourceTypeNavigationPreloadSubFrame: k = Frame; break;
        case I::ResourceTypeStylesheet: k = Css; break;
        case I::ResourceTypeScript: case I::ResourceTypeWorker: case I::ResourceTypeSharedWorker: case I::ResourceTypeServiceWorker: k = Script; break;
        case I::ResourceTypeImage: case I::ResourceTypeFavicon: k = Image; break;
        case I::ResourceTypeFontResource: k = Font; break;
        case I::ResourceTypeObject: case I::ResourceTypePluginResource: k = Object; break;
        case I::ResourceTypeMedia: k = Media; break;
        case I::ResourceTypeXhr: k = Xhr; break;
        case I::ResourceTypePing: case I::ResourceTypeCspReport: k = Ping; break;
        case I::ResourceTypeWebSocket: k = Socket; break;
        default: break;
    }
    if (match(u.toEncoded(), u.host(), i.firstPartyUrl().host(), k)) { i.block(true); emit blocked(i.firstPartyUrl()); }
}
