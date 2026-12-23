#include "notes.h"
#include "suite.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QDirIterator>
#include <QMap>
#include <QSet>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QClipboard>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QSyntaxHighlighter>
#include <QUrl>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <utility>
// A line that is only a picture. Drawings and pasted pictures live in <root>/.drawings, so they stay with the notes when those move.
struct NotePic { QString file; bool draw = false; int w = 0, h = 0; };
static NotePic notePic(const QString& line, const QString& root, const QString& dir) {
    static const QRegularExpression r("^!\\[[^\\]]*\\]\\(([^)]+)\\)\\s*$");
    const auto m = r.match(line);
    if (!m.hasMatch()) return {};
    QString u = QUrl::fromPercentEncoding(m.captured(1).toUtf8());
    if (u.startsWith("file://")) u = QUrl(u).toLocalFile();
    const int i = u.lastIndexOf(".drawings/");
    NotePic p;
    p.file = i >= 0 ? root + "/" + u.mid(i) : u.startsWith('/') ? u : dir + "/" + u;
    if (!QFile::exists(p.file)) return {};
    p.draw = i >= 0 && u.endsWith(".svg");
    const QSize s = QImageReader(p.file).size();
    if (s.isEmpty()) return {};
    p.w = p.draw ? 680 : std::min(s.width(), 680); p.h = qRound(double(p.w) * s.height() / s.width());
    if (!p.draw && p.h > 460) { p.w = p.w * 460 / p.h; p.h = 460; }
    return p;
}
// Live Markdown styling: the marks stay in the text (so the file is what you see) but step back visually.
class NoteStyle : public QSyntaxHighlighter {
  public:
    bool dark = true; QColor accent; QString root, dir;
    using QSyntaxHighlighter::QSyntaxHighlighter;
    void highlightBlock(const QString& t) override {
        const QColor dim = dark ? QColor(255, 255, 255, 77) : QColor(0, 0, 0, 72), soft = dark ? QColor(255, 255, 255, 143) : QColor(0, 0, 0, 133);
        const auto f = [](QColor c) { QTextCharFormat x; x.setForeground(c); return x; };
        const int base = 15;
        const bool title = currentBlock().blockNumber() == 0;
        setCurrentBlockState(previousBlockState() == 1 ? 1 : 0);
        if (t.startsWith("```")) { setCurrentBlockState(previousBlockState() == 1 ? 0 : 1); setFormat(0, t.size(), f(dim)); return; }
        if (previousBlockState() == 1) { QTextCharFormat m = f(dark ? QColor("#a5d6ff") : QColor("#0a3069")); m.setFontFamilies({"JetBrainsMono Nerd Font"}); setFormat(0, t.size(), m); return; }
        if (const auto p = notePic(t, root, dir); p.h > 0) {      // room for the picture: one invisible character as high as it is
            static const double lh = [] { QFont q("Inter Variable"); q.setPixelSize(100); return QFontMetricsF(q).height() / 100; }();
            QTextCharFormat a = f(QColor(0, 0, 0, 0)), b = a; a.setFontFamilies({"Inter Variable"}); a.setProperty(QTextFormat::FontPixelSize, int((p.h + 12) / lh)); b.setProperty(QTextFormat::FontPixelSize, 1);
            setFormat(0, 1, a); setFormat(1, t.size() - 1, b); return;
        }
        static const QRegularExpression head("^(#{1,3}) +(.*)$"), item("^\\s*([-*+]|\\d+[.)]) "), check("^(\\s*[-*+] \\[)([ xX])(\\] )(.*)$"), quote("^> ?"), bold("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1"), ital("(?<![*\\w])([*_])(?=[^\\s*_])(.+?)(?<=[^\\s*_])\\1(?![*\\w])"), strike("(~~)(.+?)~~"), code("`([^`]+)`"), link("\\[([^\\]]+)\\]\\(([^)]+)\\)|(https?://[^\\s)>]+)"), under("(<u>)(.+?)(</u>)"), wiki("\\[\\[([^\\]]+)\\]\\]"), tag("(?:^|(?<=\\s))#[^\\W\\d_][\\w/-]*", QRegularExpression::UseUnicodePropertiesOption);
        QTextCharFormat all;
        int off = 0;
        if (const auto m = head.match(t); m.hasMatch()) {
            const int n = m.capturedLength(1);
            all.setFontWeight(QFont::Bold); all.setProperty(QTextFormat::FontPixelSize, n == 1 ? 24 : n == 2 ? 20 : 17);
            setFormat(0, t.size(), all);
            QTextCharFormat h = all; h.setForeground(dim); setFormat(0, m.capturedStart(2), h); off = m.capturedStart(2);
        } else if (title) { all.setFontWeight(QFont::Bold); all.setProperty(QTextFormat::FontPixelSize, 24); setFormat(0, t.size(), all); }
        else if (const auto m = check.match(t); m.hasMatch()) {
            const bool on = m.captured(2) != " ";
            QTextCharFormat b = f(QColor(0, 0, 0, 0)); b.setFontFamilies({"JetBrainsMono Nerd Font"}); b.setProperty(QTextFormat::FontPixelSize, 11);
            setFormat(0, m.capturedEnd(3), b);          // the app draws a tick circle over these characters
            if (on) { all = f(dim); all.setFontStrikeOut(true); setFormat(m.capturedStart(4), m.capturedLength(4), all); }
        } else if (const auto m = item.match(t); m.hasMatch()) { QTextCharFormat b = f(accent); b.setFontWeight(QFont::Bold); setFormat(0, m.capturedEnd(1), b); }
        else if (quote.match(t).hasMatch()) { all = f(soft); all.setFontItalic(true); setFormat(0, t.size(), all); setFormat(0, 1, f(accent)); }
        const auto span = [&](const QRegularExpression& r, int mark, auto set) {
            auto it = r.globalMatch(t, off);
            while (it.hasNext()) {
                const auto m = it.next();
                for (int i = m.capturedStart(); i < m.capturedEnd(); i++) { QTextCharFormat c = format(i); set(c); if (i < m.capturedStart(mark) || i >= m.capturedEnd(mark)) c.setForeground(dim); setFormat(i, 1, c); }
            }
        };
        span(bold, 2, [](QTextCharFormat& c) { c.setFontWeight(QFont::Bold); });
        span(ital, 2, [](QTextCharFormat& c) { c.setFontItalic(true); });
        span(strike, 2, [](QTextCharFormat& c) { c.setFontStrikeOut(true); });
        span(under, 2, [](QTextCharFormat& c) { c.setFontUnderline(true); });
        span(code, 1, [&](QTextCharFormat& c) { c.setFontFamilies({"JetBrainsMono Nerd Font"}); c.setBackground(dark ? QColor(255, 255, 255, 22) : QColor(0, 0, 0, 14)); });
        for (auto k = wiki.globalMatch(t); k.hasNext();) { const auto m = k.next(); QTextCharFormat c = f(accent); c.setFontWeight(QFont::DemiBold); setFormat(m.capturedStart(), m.capturedLength(), f(dim)); setFormat(m.capturedStart(1), m.capturedLength(1), c); }
        for (auto k = tag.globalMatch(t); k.hasNext();) { const auto m = k.next(); QTextCharFormat c = f(accent); c.setFontWeight(QFont::Medium); setFormat(m.capturedStart(), m.capturedLength(), c); }
        auto it = link.globalMatch(t);
        while (it.hasNext()) { const auto m = it.next(); QTextCharFormat c = f(accent); c.setFontUnderline(true); if (m.captured(3).isEmpty()) { setFormat(m.capturedStart(), m.capturedLength(), f(dim)); setFormat(m.capturedStart(1), m.capturedLength(1), c); } else setFormat(m.capturedStart(3), m.capturedLength(3), c); }
        Q_UNUSED(base);
    }
};

NoteStore::NoteStore(QObject* p) : QObject(p) {
    m_root = qEnvironmentVariable("RICE_NOTES", QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + "/Notes");
    if (!QDir(m_root).exists()) QDir().mkpath(m_root + "/Notes");
    QFile f(m_root + "/.notes.json");
    if (f.open(QIODevice::ReadOnly)) for (const auto& v : QJsonDocument::fromJson(f.readAll()).object()["pinned"].toArray()) m_pins << v.toString();
    m_t.setSingleShot(true);
    m_t.setInterval(120);
    connect(&m_t, &QTimer::timeout, this, &NoteStore::scan);
    connect(&m_w, &QFileSystemWatcher::directoryChanged, &m_t, qOverload<>(&QTimer::start));
    scan();
}
void NoteStore::savePins() { writeAtomic(m_root + "/.notes.json", QJsonDocument(QJsonObject{{"pinned", QJsonArray::fromStringList(m_pins)}}).toJson()); }
QVariantList NoteStore::folders() const {
    QVariantList r;
    QDir d(m_root);
    for (const auto& n : d.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase)) r << QVariantMap{{"name", n}, {"count", int(QDir(d.filePath(n)).entryList({"*.md", "*.txt"}, QDir::Files).size())}};
    return r;
}
static QString plain(QString l) {
    static const QRegularExpression r("^\\s*(#{1,6} +|> ?|[-*+] \\[[ xX]\\] |[-*+] |\\d+[.)] )"), m("\\*\\*|__|~~|`|</?u>");
    return l.remove(r).remove(m).trimmed();
}
static QString clean(QString s);
static QStringList noteFiles(const QString& root) {
    QStringList l;
    QDirIterator it(root, {"*.md", "*.txt"}, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) l << it.next();
    return l;
}
QVariantList NoteStore::tags() const {
    static const QRegularExpression r("(?:^|\\s)#([\\p{L}][\\p{L}\\p{N}_/-]*)", QRegularExpression::UseUnicodePropertiesOption);
    QMap<QString, int> n;
    for (const auto& p : noteFiles(m_root)) {
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) continue;
        QSet<QString> here;
        for (auto it = r.globalMatch(QString::fromUtf8(f.read(200'000))); it.hasNext();) here << it.next().captured(1).toLower();
        for (const auto& t : here) n[t]++;
    }
    QVariantList l;
    for (auto it = n.begin(); it != n.end(); ++it) l << QVariantMap{{"name", it.key()}, {"count", it.value()}};
    return l;
}
QStringList NoteStore::titles() const { QStringList l; for (const auto& p : noteFiles(m_root)) l << QFileInfo(p).completeBaseName(); l.sort(Qt::CaseInsensitive); return l; }
QString NoteStore::find(const QString& t) const { for (const auto& p : noteFiles(m_root)) if (QFileInfo(p).completeBaseName().compare(clean(t), Qt::CaseInsensitive) == 0) return p; return {}; }
void NoteStore::scan() {
    struct N { QVariantMap m; QDateTime t; bool pin; QString title; };
    QVector<N> v;
    QStringList dirs{m_root};
    for (const auto& n : QDir(m_root).entryList(QDir::Dirs | QDir::NoDotAndDotDot)) dirs << m_root + "/" + n;
    if (m_w.directories() != dirs) { if (!m_w.directories().isEmpty()) m_w.removePaths(m_w.directories()); m_w.addPaths(dirs); }
    for (const auto& dir : dirs) {
        const QString fn = dir == m_root ? QString() : QFileInfo(dir).fileName();
        if (!m_folder.isEmpty() && fn != m_folder) continue;
        for (const auto& i : QDir(dir).entryInfoList({"*.md", "*.txt"}, QDir::Files)) {
            QFile f(i.filePath());
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString t = QString::fromUtf8(f.read(m_filter.isEmpty() ? 1500 : 2'000'000));
            if (!m_filter.isEmpty() && !t.contains(m_filter, Qt::CaseInsensitive) && !i.completeBaseName().contains(m_filter, Qt::CaseInsensitive)) continue;
            QString title, sub;
            int done = 0, todo = 0;
            for (const auto& l : t.split('\n')) { const QString s = plain(l); if (l.contains("[ ] ")) todo++; else if (l.contains("[x] ")) done++; if (s.isEmpty()) continue; if (title.isEmpty()) title = s; else if (sub.isEmpty()) sub = s; }
            if (!m_filter.isEmpty()) { const int k = t.indexOf(m_filter, 0, Qt::CaseInsensitive); if (k > title.size()) sub = "…" + t.mid(qMax(0, k - 20), 90).simplified(); }
            const bool pin = m_pins.contains(QDir(m_root).relativeFilePath(i.filePath()));
            v << N{{{"path", i.filePath()}, {"title", title.isEmpty() ? "New Note" : title.left(120)}, {"preview", sub.left(120)}, {"folder", fn}, {"time", i.lastModified()}, {"pinned", pin}, {"done", done}, {"total", done + todo}}, i.lastModified(), pin, title};
        }
    }
    std::stable_sort(v.begin(), v.end(), [this](const N& a, const N& b) { if (a.pin != b.pin) return a.pin; if (m_sort == "title") return a.title.compare(b.title, Qt::CaseInsensitive) < 0; return a.t > b.t; });
    m_list.clear();
    for (auto& n : v) m_list << n.m;
    emit changed();
}
QString NoteStore::read(const QString& p) { m_dir = QFileInfo(p).absolutePath(); QFile f(p); if (!f.open(QIODevice::ReadOnly)) return {}; m_seen[p] = QFileInfo(p).lastModified(); return QString::fromUtf8(f.readAll()).replace("\r\n", "\n"); }
bool    NoteStore::stale(const QString& p) const { return m_seen.contains(p) && QFileInfo(p).lastModified() != m_seen[p]; }
static QString fileName(const QString& text) {
    for (const auto& l : text.split('\n')) {
        QString s = plain(l);
        s.replace(QRegularExpression("[/\\\\:*?\"<>|\\x00-\\x1f]"), " ");
        s = s.simplified().left(80).trimmed();
        while (s.startsWith('.')) s.remove(0, 1);
        if (!s.isEmpty()) return s;
    }
    return "New Note";
}
QString NoteStore::write(const QString& p, const QString& text, bool rename) {
    if (p.isEmpty()) return {};
    if (!writeAtomic(p, text.toUtf8())) return {};
    m_seen[p] = QFileInfo(p).lastModified();
    if (!rename) return p;
    const QFileInfo i(p);
    const QString want = fileName(text), cur = i.completeBaseName();
    if (cur == want || (cur.startsWith(want + " ") && cur.mid(want.size() + 1).toInt() > 0)) return p;
    const QString n = uniquePath(i.path(), want, "." + i.suffix());
    if (!QFile::rename(p, n)) return p;
    m_seen[n] = m_seen.take(p);
    const QDir r(m_root);
    if (const int k = m_pins.indexOf(r.relativeFilePath(p)); k >= 0) { m_pins[k] = r.relativeFilePath(n); savePins(); }
    return n;
}
QString NoteStore::create(const QString& folder, const QString& text) {
    const QString d = m_root + "/" + (folder.isEmpty() ? "Notes" : folder);
    QDir().mkpath(d);
    const QString p = uniquePath(d, fileName(text), ".md");
    if (!writeAtomic(p, text.toUtf8())) return {};
    m_seen[p] = QFileInfo(p).lastModified();
    scan();
    return p;
}
bool NoteStore::remove(const QString& p) { const bool ok = QFile::moveToTrash(p); if (ok) { m_pins.removeAll(QDir(m_root).relativeFilePath(p)); savePins(); } scan(); return ok; }
void NoteStore::pin(const QString& p, bool on) { const QString r = QDir(m_root).relativeFilePath(p); m_pins.removeAll(r); if (on) m_pins << r; savePins(); scan(); }
QString NoteStore::move(const QString& p, const QString& folder) {
    const QFileInfo i(p);
    const QString d = m_root + "/" + folder;
    if (i.path() == d) return p;
    const QString n = uniquePath(d, i.completeBaseName(), "." + i.suffix());
    if (!QFile::rename(p, n)) return p;
    const QDir r(m_root);
    if (const int k = m_pins.indexOf(r.relativeFilePath(p)); k >= 0) { m_pins[k] = r.relativeFilePath(n); savePins(); }
    scan();
    return n;
}
QString NoteStore::duplicate(const QString& p) { const QFileInfo i(p); const QString n = uniquePath(i.path(), i.completeBaseName() + " copy", "." + i.suffix()); QFile::copy(p, n); scan(); return n; }
static QString clean(QString s) { return s.replace('/', '-').simplified().remove(QRegularExpression("^\\.+")); }
QString NoteStore::addFolder(const QString& n0) { const QString n = clean(n0); if (n.isEmpty()) return {}; QDir().mkpath(m_root + "/" + n); scan(); return n; }
QString NoteStore::renameFolder(const QString& o, const QString& n0) {
    const QString n = clean(n0);
    if (n.isEmpty() || QDir(m_root + "/" + n).exists() || !QDir(m_root).rename(o, n)) return o;
    for (auto& p : m_pins) if (p.startsWith(o + "/")) p = n + p.mid(o.size());
    savePins();
    if (m_folder == o) m_folder = n;
    scan();
    return n;
}
bool NoteStore::removeFolder(const QString& n) { if (n.isEmpty()) return false; const bool ok = QFile::moveToTrash(m_root + "/" + n); if (m_folder == n) m_folder.clear(); scan(); return ok; }
bool NoteStore::exportNote(const QString& p, const QString& to) {
    QFile f(p);
    if (!f.open(QIODevice::ReadOnly)) return false;
    const QByteArray b = f.readAll();
    if (!to.endsWith(".html")) return writeAtomic(to, b);
    QTextDocument d;
    d.setMarkdown(QString::fromUtf8(b));
    return writeAtomic(to, d.toHtml().toUtf8());
}
void NoteStore::style(QQuickTextDocument* q, bool dark, const QString& accent) {
    auto* d = q->textDocument();
    auto* h = static_cast<NoteStyle*>(d->property("noteStyle").value<QObject*>());
    if (!h) { h = new NoteStyle(d); d->setProperty("noteStyle", QVariant::fromValue<QObject*>(h)); }
    h->dark = dark; h->accent = QColor(accent); h->root = m_root; h->dir = m_dir;
    h->rehighlight();
}
QVariantList NoteStore::wrap(QQuickTextDocument* q, int a, int b, const QString& m) {
    if (a > b) std::swap(a, b);
    const QString end = m == "<u>" ? "</u>" : m;
    QTextCursor c(q->textDocument());
    c.setPosition(a); c.setPosition(b, QTextCursor::KeepAnchor);
    const QString s = c.selectedText();
    QTextCursor o(q->textDocument());
    const int max = q->textDocument()->characterCount() - 1;
    o.setPosition(qMax(0, a - int(m.size()))); o.setPosition(qMin(max, b + int(end.size())), QTextCursor::KeepAnchor);
    if (a >= m.size() && o.selectedText() == m + s + end) { o.insertText(s); return {a - int(m.size()), b - int(m.size())}; }          // already on → off
    if (s.size() >= m.size() + end.size() && s.startsWith(m) && s.endsWith(end)) { const QString t = s.mid(m.size(), s.size() - m.size() - end.size()); c.insertText(t); return {a, a + int(t.size())}; }
    c.insertText(m + s + end);
    return {a + int(m.size()), b + int(m.size())};
}
QVariantList NoteStore::prefix(QQuickTextDocument* q, int a, int b, const QString& kind) {
    if (a > b) std::swap(a, b);
    auto* d = q->textDocument();
    static const QRegularExpression any("^(\\s*)(#{1,3} +|> ?|[-*+] \\[[ xX]\\] |[-*+] |\\d+[.)] )?");
    const int f = d->findBlock(a).blockNumber(), l = d->findBlock(b).blockNumber();
    QTextCursor c(d);
    c.beginEditBlock();
    const auto mk = [&](int i) { return kind == "h1" ? QString("# ") : kind == "h2" ? "## " : kind == "h3" ? "### " : kind == "bullet" ? "- " : kind == "check" ? "- [ ] " : kind == "quote" ? "> " : QString::number(i + 1) + ". "; };
    const QString first = any.match(d->findBlockByNumber(f).text()).captured(2);
    const bool off = !first.isEmpty() && (kind == "number" ? first[0].isDigit() : kind == "check" ? first.contains('[') : first == mk(0));
    for (int i = f; i <= l; i++) {
        const auto bl = d->findBlockByNumber(i);
        const auto m = any.match(bl.text());
        const QString n = off ? QString() : mk(i - f);
        c.setPosition(bl.position() + m.capturedStart(0) + m.capturedLength(1));
        c.setPosition(bl.position() + m.capturedEnd(0), QTextCursor::KeepAnchor);
        const int del = c.position() - c.anchor();
        c.insertText(n);
        if (i == f) a = qMax(bl.position(), a + int(n.size()) - del);
        b += n.size() - del;
    }
    c.endEditBlock();
    return {a, qMax(a, b)};
}
QVariantList NoteStore::pictures(QQuickTextDocument* q) const {
    QVariantList l;
    for (auto b = q->textDocument()->begin(); b.isValid(); b = b.next())
        if (b.text().startsWith("![") && b.userState() != 1) if (const auto p = notePic(b.text(), m_root, m_dir); p.h > 0) l << QVariantMap{{"at", b.position()}, {"to", b.position() + b.length() - 1}, {"file", p.file}, {"draw", p.draw}, {"w", p.w}, {"h", p.h}};
    return l;
}
QString NoteStore::drawing(const QString& file) const { QFile f(file); return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString(); }
static QString freshPic(const QString& root, const QString& ext) { QDir().mkpath(root + "/.drawings"); return root + "/.drawings/" + QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss-zzz") + "." + ext; }
QString NoteStore::saveDrawing(const QString& file, const QString& svg) {
    const QString p = file.isEmpty() ? freshPic(m_root, "svg") : file;
    if (!writeAtomic(p, svg.toUtf8())) return {};
    return "![Drawing](../.drawings/" + QFileInfo(p).fileName() + ")";
}
QString NoteStore::addPicture(const QString& path) {
    QString p;
    if (path.isEmpty()) { const QImage i = QGuiApplication::clipboard()->image(); if (i.isNull()) return {}; p = freshPic(m_root, "png"); if (!i.save(p)) return {}; }
    else { if (QImageReader(path).size().isEmpty()) return {}; p = freshPic(m_root, QFileInfo(path).suffix().toLower() == "svg" ? "png" : QFileInfo(path).suffix().toLower()); if (path.endsWith(".svg", Qt::CaseInsensitive) ? !QImageReader(path).read().save(p) : !QFile::copy(path, p)) return {}; }
    return "![Picture](../.drawings/" + QFileInfo(p).fileName() + ")";
}
QVariantList NoteStore::checks(QQuickTextDocument* q) const {
    static const QRegularExpression r("^(\\s*[-*+] )\\[([ xX])\\] ");
    QVariantList l;
    for (auto b = q->textDocument()->begin(); b.isValid(); b = b.next())
        if (const auto m = r.match(b.text()); m.hasMatch() && b.userState() != 1) l << QVariantMap{{"at", b.position() + m.capturedStart(1)}, {"to", b.position() + m.capturedEnd(0)}, {"on", m.captured(2) != " "}};
    return l;
}
bool NoteStore::toggleCheck(QQuickTextDocument* q, int pos) {
    const auto b = q->textDocument()->findBlock(pos);
    static const QRegularExpression r("^(\\s*[-*+] \\[)([ xX])\\] ");
    const auto m = r.match(b.text());
    if (!m.hasMatch() || pos - b.position() > m.capturedEnd(0) - 1) return false;
    QTextCursor c(q->textDocument());
    c.setPosition(b.position() + m.capturedStart(2)); c.setPosition(b.position() + m.capturedEnd(2), QTextCursor::KeepAnchor);
    c.insertText(m.captured(2) == " " ? "x" : " ");
    return true;
}
int NoteStore::newline(QQuickTextDocument* q, int p) {
    auto* d = q->textDocument();
    const auto b = d->findBlock(p);
    const QString t = b.text().left(p - b.position());
    static const QRegularExpression li("^(\\s*)([-*+] (?:\\[[ xX]\\] )?|\\d+[.)] |> )(.*)$");
    QTextCursor c(d);
    c.setPosition(p);
    if (const auto m = li.match(t); m.hasMatch()) {
        if (m.captured(3).trimmed().isEmpty()) { c.setPosition(b.position(), QTextCursor::KeepAnchor); c.removeSelectedText(); return b.position(); }
        QString k = m.captured(2);
        if (k[0].isDigit()) { const int n = k.left(k.size() - 2).toInt(); k = QString::number(n + 1) + k.mid(k.size() - 2); }
        c.insertText("\n" + m.captured(1) + (k.contains('[') ? "- [ ] " : k));
        return c.position();
    }
    c.insertText("\n");
    return c.position();
}
