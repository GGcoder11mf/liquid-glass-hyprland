#pragma once
// One open text document: loading, encodings, line endings, safe saving, recovery, search, highlighting.
#include <QQuickPaintedItem>
#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QTextDocument>
#include <QTimer>
#include <QtQml/qqmlregistration.h>
namespace KSyntaxHighlighting { class SyntaxHighlighter; }
class TextFile : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument* document MEMBER m_qd WRITE setDocument)
    Q_PROPERTY(QString path READ path NOTIFY stateChanged)
    Q_PROPERTY(QString name READ name NOTIFY stateChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY stateChanged)
    Q_PROPERTY(QString encoding READ encoding WRITE setEncoding NOTIFY stateChanged)
    Q_PROPERTY(QString eol READ eol WRITE setEol NOTIFY stateChanged)
    Q_PROPERTY(bool mixedEol MEMBER m_mixed NOTIFY stateChanged)
    Q_PROPERTY(QString syntax READ syntax WRITE setSyntax NOTIFY stateChanged)
    Q_PROPERTY(bool readOnly MEMBER m_ro NOTIFY stateChanged)
    Q_PROPERTY(bool dark MEMBER m_dark WRITE setDark)
    Q_PROPERTY(QString recoveryId MEMBER m_rid)
    Q_PROPERTY(int tabWidth MEMBER m_tab NOTIFY stateChanged)
  public:
    explicit TextFile(QObject* p = nullptr);
    ~TextFile() override;
    void    setDocument(QQuickTextDocument*);
    QString path() const { return m_path; }
    QString name() const;
    bool    modified() const;
    QString encoding() const { return m_enc; }
    void    setEncoding(const QString&);
    QString eol() const { return m_eol; }
    void    setEol(const QString&);
    QString syntax() const { return m_syn; }
    void    setSyntax(const QString&);
    void    setDark(bool);
    Q_INVOKABLE QString     load(const QString& path, const QString& encoding = {});   // "" or an error
    Q_INVOKABLE QString     save(const QString& path = {}, bool force = false);         // "", "changed", "encoding" or an error
    Q_INVOKABLE bool        restore(const QString& id);
    Q_INVOKABLE void        forget();                                                   // drop the recovery copy
    Q_INVOKABLE void        flush();                                                    // write the recovery copy now
    Q_INVOKABLE bool        changedOnDisk() const;
    Q_INVOKABLE QStringList syntaxes() const;
    Q_INVOKABLE static QStringList recoverable();
    // editing helpers
    Q_INVOKABLE QVariantMap find(const QString& what, int from, bool back, bool cs, bool word, bool re) const;
    Q_INVOKABLE int         count(const QString& what, bool cs, bool word, bool re) const;
    Q_INVOKABLE int         replaceAll(const QString& what, const QString& with, bool cs, bool word, bool re, int from = 0, int to = -1);
    Q_INVOKABLE int         replaceAt(int start, int end, const QString& what, const QString& with, bool cs, bool word, bool re);
    Q_INVOKABLE QVariantMap where(int pos) const;                                       // line, column
    Q_INVOKABLE int         lineStart(int line) const;
    Q_INVOKABLE QVariantMap stats(int a, int b) const;
    Q_INVOKABLE QVariantList indent(int a, int b, int dir);
    Q_INVOKABLE int         newline(int pos);
    Q_INVOKABLE QVariantList comment(int a, int b);
    Q_INVOKABLE QVariantList lineOp(int a, int b, const QString& op);                   // dup del up down upper lower title sort trim
    Q_INVOKABLE QString     exportPdf(const QString& path, const QString& font, int px);
    Q_INVOKABLE void        print(const QString& font, int px);
  signals:
    void stateChanged();
    void edited();
  private:
    QTextDocument*     d() const { return m_qd ? m_qd->textDocument() : nullptr; }
    QRegularExpression rx(const QString&, bool cs, bool word, bool re) const;
    void               setText(const QString&);
    void               highlight();
    QString            raw() const;
    QQuickTextDocument* m_qd = nullptr;
    KSyntaxHighlighting::SyntaxHighlighter* m_hl = nullptr;
    QString   m_path, m_enc = "UTF-8", m_eol = "LF", m_syn, m_rid;
    bool      m_mixed = false, m_ro = false, m_dark = true, m_force = false, m_quiet = false;
    int       m_tab = 4;
    QDateTime m_time;
    qint64    m_size = -1;
    QTimer    m_auto;
};
// line numbers for the visible part of the text
class Gutter : public QQuickPaintedItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument* document MEMBER m_d WRITE setDoc)
    Q_PROPERTY(qreal scrollY MEMBER m_y WRITE setY)
    Q_PROPERTY(int line MEMBER m_line WRITE setLine)
    Q_PROPERTY(QColor color MEMBER m_c WRITE setC)
    Q_PROPERTY(QColor strong MEMBER m_s WRITE setS)
    Q_PROPERTY(QFont font MEMBER m_f WRITE setF)
    Q_PROPERTY(int digits READ digits NOTIFY digitsChanged)
  public:
    Gutter(QQuickItem* p = nullptr) : QQuickPaintedItem(p) { setAntialiasing(false); }
    void paint(QPainter*) override;
    void setDoc(QQuickTextDocument*);
    void setY(qreal v) { m_y = v; update(); }
    void setLine(int v) { if (v != m_line) { m_line = v; update(); } }
    void setC(QColor v) { m_c = v; update(); }
    void setS(QColor v) { m_s = v; update(); }
    void setF(QFont v) { m_f = v; update(); }
    int  digits() const { return m_digits; }
  signals:
    void digitsChanged();
  private:
    QQuickTextDocument* m_d = nullptr; qreal m_y = 0; int m_line = 0, m_digits = 2; QColor m_c, m_s; QFont m_f;
};
