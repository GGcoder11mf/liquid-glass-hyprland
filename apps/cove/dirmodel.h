#pragma once
#include "entry.h"
#include <QAbstractListModel>
#include <QProcess>
#include <QSet>
#include <QSocketNotifier>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <atomic>
#include <memory>

// Contents of one location, loaded off the main thread and kept up to date with inotify.
// Locations: /path · trash: · recents: · tag:Red · search:SCOPE?query
class DirModel : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY loadingChanged)
    Q_PROPERTY(QString sortKey MEMBER m_sort WRITE setSort NOTIFY sortChanged)
    Q_PROPERTY(bool sortDesc MEMBER m_desc WRITE setDesc NOTIFY sortChanged)
    Q_PROPERTY(bool foldersFirst MEMBER m_first WRITE setFirst NOTIFY sortChanged)
    Q_PROPERTY(QString groupBy MEMBER m_group WRITE setGroup NOTIFY sortChanged)
    Q_PROPERTY(bool showHidden MEMBER m_hidden WRITE setHidden NOTIFY sortChanged)
    Q_PROPERTY(QString filter MEMBER m_filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(bool content MEMBER m_content WRITE setContent NOTIFY filterChanged)
    // file dialogs: which files to show ("g:*.png", "m:image/*"; empty = all), only folders, only one at a time
    Q_PROPERTY(QStringList accept MEMBER m_accept WRITE setAccept NOTIFY filterChanged)
    Q_PROPERTY(bool dirsOnly MEMBER m_dirsOnly WRITE setDirsOnly NOTIFY filterChanged)
    Q_PROPERTY(bool single MEMBER m_single NOTIFY filterChanged)
    Q_PROPERTY(int current READ current WRITE setCurrent NOTIFY currentChanged)
    Q_PROPERTY(int selCount READ selCount NOTIFY selectionChanged)
    Q_PROPERTY(double selSize READ selSize NOTIFY selectionChanged)
    Q_PROPERTY(QStringList selected READ selected NOTIFY selectionChanged)
    Q_PROPERTY(double freeBytes READ freeBytes NOTIFY countChanged)
    Q_PROPERTY(bool writable READ writable NOTIFY countChanged)
  public:
    enum Role { Name = Qt::UserRole + 1, Path, IsDir, Size, MTime, KindR, Comment, Icon, Thumb, Hidden, Link, Broken, Tags, Selected, Section, Count, Orig, Mime, BTime, Look };
    explicit DirModel(QObject* p = nullptr);
    ~DirModel() override;
    int                    rowCount(const QModelIndex& = {}) const override { return m_rows.size(); }
    QVariant               data(const QModelIndex&, int) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString path() const { return m_path; }
    void    setPath(const QString&);
    int     count() const { return m_rows.size(); }
    bool    loading() const { return m_loading; }
    QString error() const { return m_error; }
    int     current() const { return m_cur; }
    void    setCurrent(int);
    int     selCount() const { return m_sel.size(); }
    double  selSize() const;
    QStringList selected() const;
    double  freeBytes() const { return m_free; }
    bool    writable() const { return m_writable; }
    void setSort(const QString& v) { if (v != m_sort) { m_sort = v; emit sortChanged(); resort(); } }
    void setDesc(bool v) { if (v != m_desc) { m_desc = v; emit sortChanged(); resort(); } }
    void setFirst(bool v) { if (v != m_first) { m_first = v; emit sortChanged(); resort(); } }
    void setGroup(const QString& v) { if (v != m_group) { m_group = v; emit sortChanged(); resort(); } }
    void setHidden(bool v) { if (v != m_hidden) { m_hidden = v; emit sortChanged(); m_path.startsWith("search:") ? reload() : resort(); } }
    void setFilter(const QString& v) { if (v != m_filter) { m_filter = v; emit filterChanged(); resort(); } }
    void setAccept(const QStringList& v) { if (v != m_accept) { m_accept = v; emit filterChanged(); resort(); } }
    void setDirsOnly(bool v) { if (v != m_dirsOnly) { m_dirsOnly = v; emit filterChanged(); resort(); } }
    void setContent(bool v) { if (v != m_content) { m_content = v; emit filterChanged(); if (m_path.startsWith("search:")) reload(); } }

    Q_INVOKABLE void        reload();
    Q_INVOKABLE void        refresh();                                   // look again without clearing the list (searches)
    Q_INVOKABLE QVariantMap get(int i) const;
    Q_INVOKABLE int         indexOf(const QString& path) const;
    Q_INVOKABLE void        click(int i, bool toggle, bool range);
    Q_INVOKABLE void        selectMany(const QVariantList& idx, const QStringList& keep);
    Q_INVOKABLE void        selectAll();
    Q_INVOKABLE void        invert();
    Q_INVOKABLE void        clear();
    Q_INVOKABLE void        selectPaths(const QStringList& paths);      // now, or as soon as they show up
    Q_INVOKABLE void        selectPattern(const QString& glob);
    Q_INVOKABLE int         typeAhead(const QString& prefix) const;
  signals:
    void pathChanged();
    void countChanged();
    void loadingChanged();
    void sortChanged();
    void filterChanged();
    void currentChanged();
    void selectionChanged();
    void loaded();
    void revealed(int index);
    void gone();                                                         // the folder itself disappeared

  private:
    using Rows = QVector<Entry>;
    struct Order { QString sort, group, filter; bool desc, first, hidden; QStringList accept; bool dirsOnly; };
    Order       order() const { return {m_sort, m_group, m_filter, m_desc, m_first, m_hidden, m_accept, m_dirsOnly}; }
    static Rows arrange(const Rows& all, const Order&, bool search);
    static Rows list(const QString& path, QString* err, const std::shared_ptr<std::atomic<int>>& gen, int g);
    void        start(bool fresh);
    void        apply(Rows rows, bool fresh);
    void        resort();
    void        watch();
    void        startSearch();
    void        flushSearch(bool done);
    void        touched(const QSet<QString>& paths);
    static QString section(const Entry&, const QString& group);

    QString m_path, m_error, m_sort = "name", m_group, m_filter;
    bool    m_desc = false, m_first = true, m_hidden = false, m_loading = false, m_quiet = false, m_content = false, m_writable = true;
    QStringList m_accept;
    bool    m_dirsOnly = false, m_single = false;
    double  m_free = -1;
    Rows    m_all, m_rows;
    QSet<QString> m_sel;
    QStringList   m_want;
    int     m_cur = -1, m_anchor = -1;
    std::shared_ptr<std::atomic<int>> m_gen;
    int     m_ifd = -1, m_wd = -1;
    QSocketNotifier* m_note = nullptr;
    QTimer  m_again, m_flush;
    QProcess* m_proc = nullptr;
    QByteArray m_buf;
    QVariantMap m_terms;
};
