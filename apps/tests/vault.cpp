#include "vault.h"
#include <QEventLoop>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QTimer>
#include <QFile>
#include <cstdio>
static int bad = 0;
static void ok(bool b, const char* what) { printf("%s %s\n", b ? "ok  " : "FAIL", what); if (!b) bad++; }
static void wait(Vault& v) { QEventLoop l; QTimer t; t.callOnTimeout([&] { if (!v.busy()) l.quit(); }); t.start(20); QTimer::singleShot(8000, &l, &QEventLoop::quit); l.exec(); }
int main(int c, char** a) {
    QGuiApplication app(c, a); const bool real = !qEnvironmentVariableIsSet("MACOS_TEST");
    printf("%s keyring\n", real ? "system" : "test");
    auto r = Ring::make();
    ok(r->put("one", {{"application", "ripple"}, {"origin", "https://a.example"}, {"username", "me"}}, "geheim = ä \"x\""), "store");
    ok(r->put("two", {{"application", "ripple"}, {"origin", "https://b.example"}, {"username", ""}}, "zwei"), "store without user name");
    auto l = r->find("ripple"); ok(l.size() == 2, "find both");
    bool f = false; for (auto& i : l) f |= i.a["origin"] == "https://a.example" && i.a["username"] == "me" && i.secret == "geheim = ä \"x\""; ok(f, "secret comes back unchanged");
    r->put("one", {{"application", "ripple"}, {"origin", "https://a.example"}, {"username", "me"}}, "neu"); l = r->find("ripple"); ok(l.size() == 2, "changing does not double it");
    r->drop({{"application", "ripple"}, {"origin", "https://a.example"}, {"username", "me"}}); l = r->find("ripple"); ok(l.size() == 1 && l[0].secret == "zwei", "clear only the one meant");
    Vault v;
    // RFC 6238, appendix B: the codes for the time now cannot be known, but key, digits and step can be compared with oathtool in vault.sh
    for (const char* alg : {"SHA1", "SHA256", "SHA512"}) { const auto m = v.code(QString("otpauth://totp/x?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&digits=8&algorithm=%1").arg(alg)); printf("code %s %s\n", alg, qPrintable(m["code"].toString())); }
    ok(v.cleanOtp("gezd gnbv gy3t qojq") == "otpauth://totp/?secret=GEZDGNBVGY3TQOJQ", "key with spaces"); ok(v.cleanOtp("hello 1").isEmpty(), "no key");
    ok(Vault::originOf("www.Example.com/login?x=1") == "https://www.example.com", "address"); ok(Vault::originOf("http://localhost:8080/a") == "http://localhost:8080", "local address"); ok(Vault::originOf("My Bank").isEmpty(), "name is no address");
    for (int k = 0; k < 3; k++) { bool s = true; QSet<QString> seen; for (int i = 0; i < 300; i++) { const auto p = v.generate(k); s &= v.strength(p) == 2 && !seen.contains(p); seen << p; } ok(s, "300 generated, all strong and different"); }
    ok(v.strength("password1") == 0 && v.strength("Passw0rd!") == 0 && v.strength("12345678") == 0 && v.strength("aaaaaaaaaaaa") == 0 && v.strength("tr7Kq!m2Zx") >= 1, "weak ones are called weak");
    QTemporaryDir d; { QFile x(d.filePath("a.csv")); (void)x.open(QIODevice::WriteOnly); x.write("name,url,username,password,note\r\nb.example,https://b.example/login,,other,\r\nShop,https://shop.example/,\"a,b\",\"p\"\"w\",\"two\nlines\"\r\nRouter,,admin,1234,\r\n"); }
    QStringList said; QObject::connect(&v, &Vault::say, [&](const QString& t) { said << t; });
    if (!real) { v.unlock("wrong"); wait(v); ok(v.locked(), "wrong password stays locked"); v.unlock("test"); wait(v); wait(v); ok(!v.locked() && v.items().size() == 1, "unlock and load");
        v.importCsv(d.filePath("a.csv")); wait(v); printf("  %s\n", qPrintable(said.value(0))); ok(v.items().size() == 3, "import adds two, keeps mine");
        QString shop; for (auto& i : v.items()) if (i.toMap()["host"] == "shop.example") { shop = i.toMap()["id"].toString(); ok(i.toMap()["pass"] == "p\"w" && i.toMap()["user"] == "a,b" && i.toMap()["notes"] == "two\nlines", "quotes and lines"); }
        ok(r->find("ripple").size() == 2, "the browser knows it too"); v.save({{"id", shop}, {"pass", "new one"}}); wait(v); v.remove(shop); wait(v); ok(r->find("ripple").size() == 1, "deleted: gone from the browser"); v.reload(); wait(v); v.restore(shop); wait(v);
        bool h = false; for (auto& i : r->find("ripple")) h |= i.secret == "new one"; ok(h, "put back"); r->put("x", {{"application", "ripple"}, {"origin", "https://shop.example"}, {"username", "a,b"}}, "browser changed it"); v.reload(); wait(v);
        for (auto& i : v.items()) if (i.toMap()["id"] == shop) ok(i.toMap()["pass"] == "browser changed it" && i.toMap()["history"].toList().size() == 2, "a change in the browser arrives, the old one is remembered");
        const auto id = v.save({{"id", shop}, {"site", "shop.example"}, {"user", "c"}}); wait(v); int n = 0; for (auto& i : r->find("ripple")) n += i.a["origin"] == "https://shop.example"; ok(n == 1 && id == shop, "renamed, not doubled");
        ok(v.exportCsv(d.filePath("o.csv")), "export"); v.lock(); ok(v.items().isEmpty(), "locked: nothing left in memory list"); }
    printf(bad ? "%d FAILED\n" : "all passed\n", bad); return bad != 0;
}
