#include "textdoc.h"
#include "suite.h"
#include <KSyntaxHighlighting/Definition>
#include <KSyntaxHighlighting/Repository>
#include <KSyntaxHighlighting/SyntaxHighlighter>
#include <KSyntaxHighlighting/Theme>
#include <QAbstractTextDocumentLayout>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPageSize>
#include <QPainter>
#include <QPdfWriter>
#include <QProcess>
#include <QStringDecoder>
#include <QStringEncoder>
#include <QTemporaryFile>
#include <QTextBlock>
#include <QTextCursor>
#include <QUuid>
#include <utility>

static KSyntaxHighlighting::Repository& repo() { static KSyntaxHighlighting::Repository r; return r; }
static QString recDir() { const QString d = stateDir() + "/textedit"; QDir().mkpath(d); return d; }

TextFile::TextFile(QObject* p) : QObject(p) {
    m_auto.setSingleShot(true);
    m_auto.setInterval(800);
    connect(&m_auto, &QTimer::timeout, this, &TextFile::flush);
}
TextFile::~TextFile() { delete m_hl; }
void TextFile::setDocument(QQuickTextDocument* q) {
    m_qd = q;
    if (!d()) return;
    d()->setUndoRedoEnabled(true);
    connect(d(), &QTextDocument::modificationChanged, this, &TextFile::stateChanged);
    connect(d(), &QTextDocument::contentsChange, this, [this](int, int a, int b) { if (m_quiet || (!a && !b)) return; m_auto.start(); emit edited(); });
}
QString TextFile::name() const { return m_path.isEmpty() ? "Untitled" : QFileInfo(m_path).fileName(); }
bool    TextFile::modified() const { return m_force || (d() && d()->isModified()); }
void    TextFile::setText(const QString& t) {
    m_quiet = true;
    delete m_hl; m_hl = nullptr;
    d()->setUndoRedoEnabled(false);
    d()->setPlainText(t);
    d()->setUndoRedoEnabled(true);
    d()->setModified(false);
    m_quiet = false;
}
// toPlainText() would turn non-breaking spaces into spaces; the raw text keeps them
QString TextFile::raw() const { QString t = d()->toRawText(); t.replace(QChar(QChar::ParagraphSeparator), '\n'); return t; }

QString TextFile::load(const QString& path, const QString& force) {
    QFile f(path);
    if (!f.exists()) return "The file doesn’t exist";
    if (QFileInfo(path).isDir()) return "This is a folder";
    if (QFileInfo(path).size() > 200'000'000) return "This file is too large for the text editor (over 200 MB)";
    if (!f.open(QIODevice::ReadOnly)) return f.errorString();
    QByteArray b = f.readAll();
    QString enc = force, text;
    if (enc.isEmpty()) {
        if (b.startsWith("\xEF\xBB\xBF")) enc = "UTF-8 BOM";
        else if (b.startsWith(QByteArray("\xFF\xFE\0\0", 4))) enc = "UTF-32LE";
        else if (b.startsWith("\xFF\xFE")) enc = "UTF-16LE";
        else if (b.startsWith("\xFE\xFF")) enc = "UTF-16BE";
        else if (b.left(8192).contains('\0')) return "This doesn’t look like a text file";
        else { QStringDecoder u(QStringDecoder::Utf8, QStringDecoder::Flag::Stateless); const QString t = u(b); if (!u.hasError()) { enc = "UTF-8"; text = t; } else enc = "Windows-1252"; }
    }
    if (text.isNull()) {
        if (enc == "UTF-8" || enc == "UTF-8 BOM") { if (b.startsWith("\xEF\xBB\xBF")) b.remove(0, 3); text = QString::fromUtf8(b); }
        else { QStringDecoder dec(enc.toLatin1().constData()); if (!dec.isValid()) return "Unknown encoding: " + enc; text = dec(b); if (text.startsWith(QChar(0xFEFF))) text.remove(0, 1); }
    }
    const qsizetype crlf = text.count("\r\n"), lf = text.count('\n') - crlf, cr = text.count('\r') - crlf;
    m_mixed = (crlf > 0) + (lf > 0) + (cr > 0) > 1;
    m_eol = crlf > lf && crlf >= cr ? "CRLF" : cr > lf ? "CR" : "LF";
    text.replace("\r\n", "\n").replace('\r', '\n');
    m_enc = enc;
    m_path = QFileInfo(path).absoluteFilePath();
    m_time = QFileInfo(path).lastModified();
    m_size = QFileInfo(path).size();
    m_ro = !QFileInfo(path).isWritable();
    m_force = false;
    setText(text);
    // tabs as wide as the file seems to want
    m_tab = path.endsWith("Makefile") || path.endsWith(".go") ? 8 : 4;
    m_syn.clear();
    if (b.size() < 3'000'000) { const auto def = repo().definitionForFileName(QFileInfo(path).fileName()); if (def.isValid()) m_syn = def.name(); else if (text.startsWith("#!")) m_syn = text.section('\n', 0, 0).contains("python") ? "Python" : "Bash"; }
    highlight();
    emit stateChanged();
    return {};
}
bool TextFile::changedOnDisk() const {
    if (m_path.isEmpty()) return false;
    const QFileInfo i(m_path);
    return i.exists() ? i.lastModified() != m_time || i.size() != m_size : m_size >= 0;
}
QString TextFile::save(const QString& to, bool force) {
    const QString path = to.isEmpty() ? m_path : to;
    if (path.isEmpty()) return "No file name";
    if (!force && path == m_path && QFileInfo::exists(path) && changedOnDisk()) return "changed";
    QString t = raw();
    if (m_eol == "CRLF") t.replace('\n', "\r\n"); else if (m_eol == "CR") t.replace('\n', '\r');
    QByteArray b;
    if (m_enc == "UTF-8") b = t.toUtf8();
    else if (m_enc == "UTF-8 BOM") b = "\xEF\xBB\xBF" + t.toUtf8();
    else {
        QStringEncoder e(m_enc.toLatin1().constData(), QStringEncoder::Flag::WriteBom);
        if (!e.isValid()) return "Unknown encoding: " + m_enc;
        b = e(t);
        QStringDecoder back(m_enc.toLatin1().constData());
        QString r = back(b);
        if (r.startsWith(QChar(0xFEFF))) r.remove(0, 1);
        if (e.hasError() || r != t) return "encoding";                 // some characters can't be written this way
    }
    QString err;
    if (!writeAtomic(path, b, &err)) return err.isEmpty() ? "Couldn’t save the file" : err;
    const bool renamed = path != m_path;
    m_path = QFileInfo(path).absoluteFilePath();
    m_time = QFileInfo(path).lastModified();
    m_size = QFileInfo(path).size();
    m_ro = false; m_mixed = false; m_force = false;
    d()->setModified(false);
    forget();
    if (renamed) { const auto def = repo().definitionForFileName(QFileInfo(path).fileName()); if (def.isValid()) m_syn = def.name(); highlight(); }
    emit stateChanged();
    return {};
}
void TextFile::setEncoding(const QString& e) { if (e == m_enc) return; m_enc = e; m_force = true; m_auto.start(); emit stateChanged(); }
void TextFile::setEol(const QString& e) { if (e == m_eol && !m_mixed) return; m_eol = e; m_mixed = false; m_force = true; m_auto.start(); emit stateChanged(); }

// ── recovery: unsaved text is on disk within a second of typing ──
void TextFile::flush() {
    m_auto.stop();
    if (!d() || !modified()) { forget(); return; }
    if (m_path.isEmpty() && d()->isEmpty()) { forget(); return; }
    if (m_rid.isEmpty()) m_rid = QUuid::createUuid().toString(QUuid::WithoutBraces);
    QJsonObject o{{"path", m_path}, {"encoding", m_enc}, {"eol", m_eol}, {"syntax", m_syn}, {"text", raw()}, {"mtime", m_time.toMSecsSinceEpoch()}, {"size", m_size}};
    writeAtomic(recDir() + "/" + m_rid + ".json", QJsonDocument(o).toJson(QJsonDocument::Compact));
}
void TextFile::forget() { m_auto.stop(); if (!m_rid.isEmpty()) QFile::remove(recDir() + "/" + m_rid + ".json"); }
QStringList TextFile::recoverable() {
    QStringList l;
    for (const auto& f : QDir(recDir()).entryInfoList({"*.json"}, QDir::Files, QDir::Time | QDir::Reversed)) l << f.completeBaseName();
    return l;
}
bool TextFile::restore(const QString& id) {
    QFile f(recDir() + "/" + id + ".json");
    if (!f.open(QIODevice::ReadOnly)) return false;
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    if (!o.contains("text")) return false;
    m_rid = id;
    m_path = o["path"].toString(); m_enc = o["encoding"].toString("UTF-8"); m_eol = o["eol"].toString("LF"); m_syn = o["syntax"].toString();
    m_time = QDateTime::fromMSecsSinceEpoch(qint64(o["mtime"].toDouble())); m_size = qint64(o["size"].toDouble(-1));
    setText(o["text"].toString());
    m_force = true;
    highlight();
    emit stateChanged();
    return true;
}

// ── highlighting ──
void TextFile::setDark(bool v) { m_dark = v; if (m_hl) { m_hl->setTheme(repo().theme(m_dark ? "GitHub Dark" : "GitHub Light")); m_quiet = true; m_hl->rehighlight(); m_quiet = false; } }
void TextFile::setSyntax(const QString& s) { m_syn = s; highlight(); emit stateChanged(); }
void TextFile::highlight() {
    if (!d()) return;
    const auto def = repo().definitionForName(m_syn);
    m_quiet = true;
    const bool mod = d()->isModified();
    if (m_syn.isEmpty() || !def.isValid()) { delete m_hl; m_hl = nullptr; }
    else {
        if (!m_hl) { m_hl = new KSyntaxHighlighting::SyntaxHighlighter(d()); auto t = repo().theme(m_dark ? "GitHub Dark" : "GitHub Light"); if (!t.isValid()) t = repo().defaultTheme(m_dark ? KSyntaxHighlighting::Repository::DarkTheme : KSyntaxHighlighting::Repository::LightTheme); m_hl->setTheme(t); }
        m_hl->setDefinition(def);
    }
    d()->setModified(mod);
    m_quiet = false;
}
QStringList TextFile::syntaxes() const {
    QStringList l;
    for (const auto& x : repo().definitions()) if (!x.isHidden()) l << x.name();
    l.sort(Qt::CaseInsensitive);
    return l;
}

// ── search ──
QRegularExpression TextFile::rx(const QString& w, bool cs, bool word, bool re) const {
    QString p = re ? w : QRegularExpression::escape(w);
    if (word) p = "\\b(?:" + p + ")\\b";
    auto o = QRegularExpression::MultilineOption | QRegularExpression::UseUnicodePropertiesOption;
    if (!cs) o |= QRegularExpression::CaseInsensitiveOption;
    return QRegularExpression(p, o);
}
QVariantMap TextFile::find(const QString& w, int from, bool back, bool cs, bool word, bool re) const {
    if (w.isEmpty() || !d()) return {};
    const auto r = rx(w, cs, word, re);
    if (!r.isValid()) return {{"error", r.errorString()}};
    const QString t = raw();
    QRegularExpressionMatch m;
    int n = 0, idx = 0, start = -1, end = -1;
    auto it = r.globalMatch(t);
    QVector<QPair<int, int>> all;
    while (it.hasNext()) { m = it.next(); if (m.capturedLength() == 0) continue; all << qMakePair(int(m.capturedStart()), int(m.capturedEnd())); }
    n = all.size();
    if (!n) return {{"count", 0}};
    if (back) { idx = n - 1; for (int i = n - 1; i >= 0; i--) if (all[i].first < from) { idx = i; break; } }
    else { idx = 0; for (int i = 0; i < n; i++) if (all[i].first >= from) { idx = i; break; } }
    start = all[idx].first; end = all[idx].second;
    return {{"start", start}, {"end", end}, {"index", idx + 1}, {"count", n}};
}
int TextFile::count(const QString& w, bool cs, bool word, bool re) const { return find(w, 0, false, cs, word, re).value("count", 0).toInt(); }
static QString expand(const QRegularExpressionMatch& m, const QString& with, bool re) {
    if (!re) return with;
    QString o;
    for (int i = 0; i < with.size(); i++) {
        if ((with[i] == '\\' || with[i] == '$') && i + 1 < with.size()) {
            const QChar c = with[i + 1];
            if (c.isDigit()) { o += m.captured(c.digitValue()); i++; continue; }
            if (with[i] == '\\') { o += c == 'n' ? '\n' : c == 't' ? '\t' : c; i++; continue; }
        }
        o += with[i];
    }
    return o;
}
int TextFile::replaceAll(const QString& w, const QString& with, bool cs, bool word, bool re, int from, int to) {
    const auto r = rx(w, cs, word, re);
    if (w.isEmpty() || !r.isValid()) return 0;
    const QString t = raw();
    QVector<std::tuple<int, int, QString>> ops;
    auto it = r.globalMatch(t);
    while (it.hasNext()) { const auto m = it.next(); if (m.capturedStart() < from || (to >= 0 && m.capturedEnd() > to) || !m.capturedLength()) continue; ops << std::make_tuple(int(m.capturedStart()), int(m.capturedEnd()), expand(m, with, re)); }
    if (ops.isEmpty()) return 0;
    QTextCursor c(d());
    c.beginEditBlock();                                                 // one undo step
    for (int i = ops.size() - 1; i >= 0; i--) { c.setPosition(std::get<0>(ops[i])); c.setPosition(std::get<1>(ops[i]), QTextCursor::KeepAnchor); c.insertText(std::get<2>(ops[i])); }
    c.endEditBlock();
    return ops.size();
}
int TextFile::replaceAt(int a, int b, const QString& w, const QString& with, bool cs, bool word, bool re) {
    const auto m = rx(w, cs, word, re).match(raw(), a);
    if (!m.hasMatch() || m.capturedStart() != a || m.capturedEnd() != b) return -1;
    const QString s = expand(m, with, re);
    QTextCursor c(d());
    c.setPosition(a); c.setPosition(b, QTextCursor::KeepAnchor); c.insertText(s);
    return a + s.size();
}

// ── editing ──
QVariantMap TextFile::where(int p) const {
    if (!d()) return {};
    const auto b = d()->findBlock(p);
    return {{"line", b.blockNumber() + 1}, {"column", p - b.position() + 1}, {"lines", d()->blockCount()}};
}
int TextFile::lineStart(int l) const { const auto b = d()->findBlockByNumber(qBound(0, l - 1, d()->blockCount() - 1)); return b.position(); }
QVariantMap TextFile::stats(int a, int b) const {
    if (!d()) return {};
    QString t = raw();
    if (a != b) t = t.mid(qMin(a, b), qAbs(b - a));
    int words = 0, chars = 0; bool in = false;
    for (const QChar c : t) { if (!c.isLowSurrogate()) chars++; const bool w = c.isLetterOrNumber() || c == '_' || c == '\'' || c == QChar(0x2019) || c.isSurrogate(); if (w && !in) words++; in = w; }
    return {{"words", words}, {"chars", chars}};
}
QVariantList TextFile::indent(int a, int b, int dir) {
    QTextCursor c(d());
    if (a > b) std::swap(a, b);
    const int f = d()->findBlock(a).blockNumber();
    int l = d()->findBlock(b).blockNumber();
    if (b > a && l > f && d()->findBlock(b).position() == b) l--;
    c.beginEditBlock();
    for (int i = f; i <= l; i++) {
        const auto bl = d()->findBlockByNumber(i);
        c.setPosition(bl.position());
        if (dir > 0) { if (bl.length() > 1 || f == l) { c.insertText(QString(m_tab, ' ')); if (bl.position() < a || i == f) a += i == f ? m_tab : 0; b += m_tab; } }
        else {
            const QString t = bl.text(); int n = 0;
            if (t.startsWith('\t')) n = 1; else while (n < m_tab && n < t.size() && t[n] == ' ') n++;
            c.setPosition(bl.position() + n, QTextCursor::KeepAnchor); c.removeSelectedText();
            if (i == f) a = qMax(bl.position(), a - n);
            b -= n;
        }
    }
    c.endEditBlock();
    return {a, qMax(a, b)};
}
int TextFile::newline(int p) {                                           // keep the indentation of the line above
    const auto b = d()->findBlock(p);
    const QString t = b.text().left(p - b.position());
    int n = 0;
    while (n < t.size() && (t[n] == ' ' || t[n] == '\t')) n++;
    QString in = t.left(n);
    static const QRegularExpression li("^(\\s*)([-*+] (?:\\[[ xX]\\] )?|\\d+[.)] )(.*)$");
    if (m_syn == "Markdown") {
        if (const auto m = li.match(t); m.hasMatch()) {
            QTextCursor c(d());
            c.setPosition(p);
            if (m.captured(3).isEmpty()) { c.setPosition(b.position(), QTextCursor::KeepAnchor); c.removeSelectedText(); return b.position(); }   // empty item ends the list
            QString mk = m.captured(2);
            if (mk[0].isDigit()) mk = QString::number(mk.left(mk.indexOf(QRegularExpression("[.)]"))).toInt() + 1) + mk.mid(mk.indexOf(QRegularExpression("[.)]")));
            c.insertText("\n" + m.captured(1) + mk.replace("[x]", "[ ]").replace("[X]", "[ ]"));
            return c.position();
        }
    }
    if (!t.trimmed().isEmpty() && QString("{[(:").contains(t.trimmed().back()) && !m_syn.isEmpty() && m_syn != "Markdown") in += QString(m_tab, ' ');
    QTextCursor c(d());
    c.setPosition(p);
    c.insertText("\n" + in);
    return c.position();
}
QVariantList TextFile::comment(int a, int b) {
    const auto def = repo().definitionForName(m_syn);
    QString k = def.singleLineCommentMarker();
    if (k.isEmpty()) return {a, b};
    if (a > b) std::swap(a, b);
    const int f = d()->findBlock(a).blockNumber(), l = d()->findBlock(b).blockNumber();
    bool all = true;
    for (int i = f; i <= l; i++) { const QString t = d()->findBlockByNumber(i).text().trimmed(); if (!t.isEmpty() && !t.startsWith(k)) all = false; }
    QTextCursor c(d());
    c.beginEditBlock();
    for (int i = f; i <= l; i++) {
        const auto bl = d()->findBlockByNumber(i);
        const QString t = bl.text();
        if (t.trimmed().isEmpty()) continue;
        int n = 0;
        while (n < t.size() && t[n].isSpace()) n++;
        c.setPosition(bl.position() + n);
        if (all) { const int len = k.size() + (t.mid(n + k.size()).startsWith(' ') ? 1 : 0); c.setPosition(bl.position() + n + len, QTextCursor::KeepAnchor); c.removeSelectedText(); b -= len; if (i == f) a = qMax(bl.position(), a - len); }
        else { c.insertText(k + " "); b += k.size() + 1; if (i == f) a += k.size() + 1; }
    }
    c.endEditBlock();
    return {a, b};
}
QVariantList TextFile::lineOp(int a, int b, const QString& op) {
    if (a > b) std::swap(a, b);
    auto f = d()->findBlock(a), l = d()->findBlock(b);
    QTextCursor c(d());
    c.beginEditBlock();
    const auto finish = [&](int x, int y) { c.endEditBlock(); return QVariantList{x, y}; };
    if (op == "upper" || op == "lower" || op == "title") {
        if (a == b) { a = f.position(); b = a + f.length() - 1; }
        c.setPosition(a); c.setPosition(b, QTextCursor::KeepAnchor);
        QString t = c.selectedText();
        if (op == "title") { bool st = true; for (auto& ch : t) { ch = st ? ch.toUpper() : ch.toLower(); st = !ch.isLetterOrNumber() && ch != '\''; } } else t = op == "upper" ? t.toUpper() : t.toLower();
        c.insertText(t);
        return finish(a, a + t.size());
    }
    const int s = f.position(), e = l.position() + l.length() - 1;
    c.setPosition(s); c.setPosition(e, QTextCursor::KeepAnchor);
    const QString body = c.selectedText();
    if (op == "dup") { c.setPosition(e); c.insertText("\n" + body); return finish(a + body.size() + 1, b + body.size() + 1); }
    if (op == "del") { if (l.next().isValid()) c.setPosition(s), c.setPosition(e + 1, QTextCursor::KeepAnchor); else if (s > 0) c.setPosition(s - 1), c.setPosition(e, QTextCursor::KeepAnchor); c.removeSelectedText(); const int p = qMin(s, d()->characterCount() - 1); return finish(p, p); }
    if (op == "up" && f.previous().isValid()) { const auto p = f.previous(); const QString t = p.text(); const int n = p.length(); c.setPosition(e); c.insertText("\n" + t); c.setPosition(p.position()); c.setPosition(p.position() + n, QTextCursor::KeepAnchor); c.removeSelectedText(); return finish(a - n, b - n); }
    if (op == "down" && l.next().isValid()) { const auto x = l.next(); const QString t = x.text(); const int n = x.length(); c.setPosition(e); c.setPosition(e + n, QTextCursor::KeepAnchor); c.removeSelectedText(); c.setPosition(s); c.insertText(t + "\n"); return finish(a + n, b + n); }
    if (op == "sort" || op == "trim") {
        if (a == b) { c.select(QTextCursor::Document); }
        QStringList ls = c.selectedText().split(QChar(QChar::ParagraphSeparator));
        const int st = c.selectionStart();
        if (op == "sort") { const bool tail = a == b && !ls.isEmpty() && ls.last().isEmpty(); if (tail) ls.removeLast(); ls.sort(Qt::CaseInsensitive); if (tail) ls << QString(); }
        else for (auto& x : ls) { int n = x.size(); while (n && x[n - 1].isSpace()) n--; x.truncate(n); }
        const QString t = ls.join('\n');
        c.insertText(t);
        return finish(a == b ? qMin(a, int(t.size())) : st, a == b ? qMin(a, int(t.size())) : st + int(t.size()));
    }
    return finish(a, b);
}
QString TextFile::exportPdf(const QString& path, const QString& font, int px) {
    QPdfWriter w(path);
    w.setPageSize(QPageSize(QPageSize::A4));
    w.setPageMargins(QMarginsF(18, 18, 18, 18), QPageLayout::Millimeter);
    w.setTitle(name());
    w.setCreator("Text Editor");
    QTextDocument x;
    x.setPlainText(raw());
    QFont f(font);
    f.setPointSizeF(px * 0.72);
    x.setDefaultFont(f);
    std::unique_ptr<KSyntaxHighlighting::SyntaxHighlighter> h;
    if (const auto def = repo().definitionForName(m_syn); !m_syn.isEmpty() && def.isValid()) { h.reset(new KSyntaxHighlighting::SyntaxHighlighter(&x)); h->setTheme(repo().theme("GitHub Light")); h->setDefinition(def); h->rehighlight(); }
    x.print(&w);
    return QFileInfo(path).size() > 0 ? QString() : QString("Couldn’t write the PDF");
}
void TextFile::print(const QString& font, int px) {
    const QString p = QDir::tempPath() + "/rice-print-" + QUuid::createUuid().toString(QUuid::Id128) + ".pdf";
    if (exportPdf(p, font, px).isEmpty()) QProcess::startDetached("sh", {"-c", "lp -t \"$2\" \"$1\" && sleep 5; rm -f \"$1\"", "sh", p, name()});
}

// ── gutter ──
void Gutter::setDoc(QQuickTextDocument* q) {
    m_d = q;
    if (!q || !q->textDocument()) return;
    auto* d = q->textDocument();
    const auto n = [this, d] { const int k = qMax(2, int(QString::number(d->blockCount()).size())); if (k != m_digits) { m_digits = k; emit digitsChanged(); } update(); };
    connect(d, &QTextDocument::blockCountChanged, this, n);
    connect(d->documentLayout(), &QAbstractTextDocumentLayout::update, this, [this] { update(); });
    connect(d->documentLayout(), &QAbstractTextDocumentLayout::documentSizeChanged, this, [this] { update(); });
    n();
}
void Gutter::paint(QPainter* p) {
    if (!m_d || !m_d->textDocument()) return;
    auto* d = m_d->textDocument();
    auto* l = d->documentLayout();
    p->setFont(m_f);
    // first visible block by bisection: opening a big file must not make scrolling slow
    int lo = 0, hi = d->blockCount() - 1;
    while (lo < hi) { const int m = (lo + hi) / 2; if (l->blockBoundingRect(d->findBlockByNumber(m)).bottom() < m_y) lo = m + 1; else hi = m; }
    for (auto b = d->findBlockByNumber(lo); b.isValid(); b = b.next()) {
        const QRectF r = l->blockBoundingRect(b);
        if (r.top() - m_y > height()) break;
        const qreal lh = b.layout()->lineCount() ? b.layout()->lineAt(0).height() : r.height();
        const bool on = b.blockNumber() + 1 == m_line;
        p->setPen(on ? m_s : m_c);
        p->drawText(QRectF(0, r.top() - m_y, width() - 12, lh), Qt::AlignRight | Qt::AlignVCenter, QString::number(b.blockNumber() + 1));
    }
}
