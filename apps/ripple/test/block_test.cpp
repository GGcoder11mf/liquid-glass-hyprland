// rice-ripple-test DIR-WITH-LISTS : correctness of single rules, then the real lists
#include "../blocker.h"
#include <QCoreApplication>
#include <QElapsedTimer>
#include <QFile>
#include <cstdio>
static int bad = 0, good = 0;
#define OK(x) do { if (x) good++; else { bad++; printf("FAIL line %d: %s\n", __LINE__, #x); } } while (0)
int main(int c, char** v) {
    QCoreApplication app(c, v);
    const auto hit = [](const char* rules, const char* url, const char* site, int t = Blocker::Script) { Blocker b; b.parse({rules}); const QUrl u(url); return b.match(u.toEncoded(), u.host(), site, t); };
    OK(hit("||ads.com^", "https://ads.com/x.js", "a.org")); OK(hit("||ads.com^", "https://cdn.ads.com/x.js", "a.org")); OK(!hit("||ads.com^", "https://badads.com/x.js", "a.org")); OK(!hit("||ads.com^", "https://a.org/?u=ads.com", "a.org")); OK(!hit("||ads.com^", "https://ads.com.evil.net/x", "a.org"));
    OK(hit("||x.com/ad/*.gif|", "https://x.com/ad/1.gif", "a.org", Blocker::Image)); OK(!hit("||x.com/ad/*.gif|", "https://x.com/ad/1.gif?z", "a.org", Blocker::Image));
    OK(hit("/banner/*/img^", "https://x.com/banner/foo/img?a", "a.org")); OK(hit("/banner/*/img^", "https://x.com/banner/foo/img", "a.org")); OK(!hit("/banner/*/img^", "https://x.com/banner/foo/imgs", "a.org"));
    OK(hit("|https://t.", "https://t.co/x", "a.org")); OK(!hit("|https://t.", "https://a.co/https://t.", "a.org"));
    OK(hit("||t.com^$third-party", "https://t.com/a", "a.org")); OK(!hit("||t.com^$third-party", "https://t.com/a", "www.t.com")); OK(hit("||t.com^$script", "https://t.com/a", "a.org")); OK(!hit("||t.com^$~script", "https://t.com/a", "a.org")); OK(!hit("||t.com^$image", "https://t.com/a", "a.org"));
    OK(hit("/a.js$domain=n.org|~m.n.org", "https://t.com/a.js", "n.org")); OK(!hit("/a.js$domain=n.org|~m.n.org", "https://t.com/a.js", "m.n.org")); OK(!hit("/a.js$domain=n.org", "https://t.com/a.js", "z.org"));
    OK(!hit("||ads.com^\n@@||ads.com/ok.js", "https://ads.com/ok.js", "a.org")); OK(hit("||ads.com^$important\n@@||ads.com^", "https://ads.com/ok.js", "a.org")); OK(!hit("! note\n[Adblock]\n/^re[0-9]+/\n||x.com^$csp=a", "https://x.com/", "a.org"));
    OK(hit("-ad-300.", "https://x.com/b-AD-300.png", "a.org", Blocker::Image)); OK(hit("||p.com^$popup", "https://p.com/", "a.org", Blocker::Popup)); OK(!hit("||p.com^", "https://p.com/", "a.org", Blocker::Popup)); OK(!hit("||p.com^$popup", "https://p.com/", "a.org"));
    { Blocker b; b.parse({"##.ad\na.org##.x\na.org#@#.ad\n~b.org##.y\nc.org##.z{a}\nd.org#?#p:-abp-has(a)"}); OK(b.hide("b.org", {".ad", ".no"}) == QStringList{".ad"}); OK(b.hide("www.a.org", {".ad"}) == QStringList{".x"}); OK(b.hide("c.org", {}).isEmpty()); b.parse({"##ins.gg\n###id1\n##a[href*=\".x\"]\n##DIV[a=\"b\"] > .q\n##.no\n#@#.no"}); OK(b.hide("c.org", {".gg"}) == QStringList{"ins.gg"}); OK(b.hide("c.org", {"#id1"}) == QStringList{"#id1"}); OK(b.hide("c.org", {}) == QStringList{"a[href*=\".x\"]"}); OK(b.hide("c.org", {".q"}).size() == 1); OK(b.hide("c.org", {".no"}).isEmpty()); b.parse({"##.ad"}); b.setOff({"b.org"}); OK(b.hide("b.org", {".ad"}).isEmpty()); }
    OK(siteOf("a.b.example.co.uk") == "example.co.uk"); OK(siteOf("www.x.com") == "x.com"); OK(siteOf("10.0.0.1") == "10.0.0.1"); OK(siteOf("localhost") == "localhost");
    if (c > 1) {
        QVector<QByteArray> l;
        for (const char* n : {"easylist.txt", "easyprivacy.txt", "cookies.txt"}) { QFile f(QString(v[1]) + "/" + n); if (f.open(QIODevice::ReadOnly)) l << f.readAll(); }
        Blocker b; QElapsedTimer t; t.start(); const int n = b.parse(l); printf("parsed %d lines in %lld ms\n", n, t.elapsed());
        const auto m = [&](const char* u, const char* s, int k = Blocker::Script) { const QUrl q(u); return b.match(q.toEncoded(), q.host(), s, k); };
        for (const char* u : {"https://www.googletagmanager.com/gtag/js?id=G-1", "https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js", "https://securepubads.g.doubleclick.net/tag/js/gpt.js", "https://www.google-analytics.com/analytics.js", "https://static.criteo.net/js/ld/ld.js", "https://cdn.taboola.com/libtrc/x/loader.js"}) OK(m(u, "news.example.com"));
        for (const char* u : {"https://code.jquery.com/jquery-3.7.1.min.js", "https://cdn.jsdelivr.net/npm/vue", "https://www.youtube.com/s/player/a/base.js", "https://github.githubassets.com/assets/app.js", "https://en.wikipedia.org/w/load.php", "https://www.gstatic.com/x.js"}) OK(!m(u, "news.example.com"));
        OK(!m("https://github.com/x.js", "github.com")); OK(!m("https://www.google.com/recaptcha/api.js", "a.org"));
        t.restart(); int h = 0; for (int i = 0; i < 20000; i++) h += m("https://images.example.com/assets/2026/12/some-long-file-name-for-testing.min.js?version=12345&cache=no", "www.example.com"); printf("%.1f µs a request\n", t.nsecsElapsed() / 20000.0 / 1000);
        printf("everywhere: %d\n", int(b.hide("localhost", {}).size())); printf("hidden: %s\n", qPrintable(b.hide("localhost", {"#google_ads_x", ".ad-banner", ".adsbox", ".adsbygoogle"}).join(" ")));
    }
    printf("%d passed, %d failed\n", good, bad);
    return bad;
}
