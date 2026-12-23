#pragma once
// Notes are plain Markdown files: ~/Documents/Notes/<Folder>/<Title>.md. Pins live in ~/Documents/Notes/.notes.json.
#include <QFileSystemWatcher>
#include <QObject>
#include <QQuickTextDocument>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
class NoteStore : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString root READ root CONSTANT)
    Q_PROPERTY(QVariantList folders READ folders NOTIFY changed)
    Q_PROPERTY(QString folder MEMBER m_folder WRITE setFolder NOTIFY changed)        // "" = all
    Q_PROPERTY(QString filter MEMBER m_filter WRITE setFilter NOTIFY changed)
    Q_PROPERTY(QString sort MEMBER m_sort WRITE setSort NOTIFY changed)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY changed)
    Q_PROPERTY(QVariantList tags READ tags NOTIFY changed)                            // [{name,count}] of every #tag
  public:
    explicit NoteStore(QObject* p = nullptr);
    QString      root() const { return m_root; }
    QVariantList folders() const;
    QVariantList notes() const { return m_list; }
    void setFolder(const QString& f) { m_folder = f; scan(); }
    void setFilter(const QString& f) { m_filter = f; scan(); }
    void setSort(const QString& f) { m_sort = f; scan(); }
    QVariantList tags() const;
    Q_INVOKABLE QStringList titles() const;                                             // every note, any folder
    Q_INVOKABLE QString find(const QString& title) const;                               // path of the note with this title
    Q_INVOKABLE QString read(const QString& path);
    Q_INVOKABLE QString write(const QString& path, const QString& text, bool rename);     // returns the (new) path
    Q_INVOKABLE QString create(const QString& folder, const QString& text = {});
    Q_INVOKABLE bool    remove(const QString& path);
    Q_INVOKABLE void    pin(const QString& path, bool on);
    Q_INVOKABLE QString move(const QString& path, const QString& folder);
    Q_INVOKABLE QString duplicate(const QString& path);
    Q_INVOKABLE QString addFolder(const QString& name);
    Q_INVOKABLE QString renameFolder(const QString& old, const QString& name);
    Q_INVOKABLE bool    removeFolder(const QString& name);
    Q_INVOKABLE bool    exportNote(const QString& path, const QString& to);
    Q_INVOKABLE bool    stale(const QString& path) const;                                // edited by another program
    // formatting on the open document
    Q_INVOKABLE void         style(QQuickTextDocument* d, bool dark, const QString& accent);
    Q_INVOKABLE QVariantList wrap(QQuickTextDocument* d, int a, int b, const QString& mark);
    Q_INVOKABLE QVariantList prefix(QQuickTextDocument* d, int a, int b, const QString& kind);     // h1 h2 h3 bullet number check quote
    Q_INVOKABLE QVariantList checks(QQuickTextDocument* d) const;
    Q_INVOKABLE bool         toggleCheck(QQuickTextDocument* d, int pos);
    Q_INVOKABLE QVariantList pictures(QQuickTextDocument* d) const;                  // lines that are only ![](file): [{ at, to, file, draw, w, h }]
    Q_INVOKABLE QString      drawing(const QString& file) const;                        // the .svg as text
    Q_INVOKABLE QString      saveDrawing(const QString& file, const QString& svg);       // file "" = new; returns the Markdown line
    Q_INVOKABLE QString      addPicture(const QString& path = {});                        // copies it in; "" = from the clipboard
    Q_INVOKABLE int          newline(QQuickTextDocument* d, int pos);
  signals:
    void changed();
  private:
    void    scan();
    void    savePins();
    QString m_dir;      // of the open note
    QString m_root, m_folder, m_filter, m_sort = "modified";
    QStringList m_pins;
    QVariantList m_list;
    QFileSystemWatcher m_w;
    QTimer m_t;
    QHash<QString, QDateTime> m_seen;
};
