#include "portal.h"
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QUrl>
#ifdef HAVE_KWINDOWSYSTEM
#include <KWindowSystem>
#endif

#define PAIR(T, A, B)                                                                                                               \
    QDBusArgument& operator<<(QDBusArgument& a, const T& v) { a.beginStructure(); a << v.A << v.B; a.endStructure(); return a; }     \
    const QDBusArgument& operator>>(const QDBusArgument& a, T& v) { a.beginStructure(); a >> v.A >> v.B; a.endStructure(); return a; }
PAIR(FilterRule, kind, what)
PAIR(Filter, name, rules)
PAIR(ChoiceOption, id, label)
PAIR(Chosen, id, value)
QDBusArgument& operator<<(QDBusArgument& a, const Choice& v) { a.beginStructure(); a << v.id << v.label << v.options << v.value; a.endStructure(); return a; }
const QDBusArgument& operator>>(const QDBusArgument& a, Choice& v) { a.beginStructure(); a >> v.id >> v.label >> v.options >> v.value; a.endStructure(); return a; }

// the caller can take its question back
class PortalRequest : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.impl.portal.Request")
  public:
    using QObject::QObject;
  public slots:
    void Close() { FilePortal::instance()->drop(objectName()); }
};

class FileChooser : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.impl.portal.FileChooser")
  public:
    using QObject::QObject;
  public slots:
    uint OpenFile(const QDBusObjectPath& h, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m, QVariantMap&) { return ask("open", h, app, parent, title, o, m); }
    uint SaveFile(const QDBusObjectPath& h, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m, QVariantMap&) { return ask("save", h, app, parent, title, o, m); }
    uint SaveFiles(const QDBusObjectPath& h, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m, QVariantMap&) { return ask("saves", h, app, parent, title, o, m); }

  private:
    uint ask(const char* kind, const QDBusObjectPath& h, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m) {
        m.setDelayedReply(true);
        FilePortal::instance()->ask(kind, h, app, parent, title, o, m);
        return 0;
    }
};

FilePortal* FilePortal::instance() {
    static FilePortal* p = new FilePortal(qApp);
    return p;
}
void FilePortal::start() {
    qDBusRegisterMetaType<FilterRule>(); qDBusRegisterMetaType<QList<FilterRule>>();
    qDBusRegisterMetaType<Filter>(); qDBusRegisterMetaType<QList<Filter>>();
    qDBusRegisterMetaType<ChoiceOption>(); qDBusRegisterMetaType<QList<ChoiceOption>>();
    qDBusRegisterMetaType<Choice>(); qDBusRegisterMetaType<QList<Choice>>();
    qDBusRegisterMetaType<Chosen>(); qDBusRegisterMetaType<QList<Chosen>>();
    auto bus = QDBusConnection::sessionBus();
    bus.registerObject("/org/freedesktop/portal/desktop", new FileChooser(this), QDBusConnection::ExportAllSlots);
    bus.registerService("org.freedesktop.impl.portal.desktop.rice");
}

// paths arrive as bytes with a final zero
static QString bytes(const QVariant& v) {
    QByteArray b = v.toByteArray();
    while (b.endsWith('\0')) b.chop(1);
    return QString::fromLocal8Bit(b);
}
static QVariantMap filterMap(const Filter& f) {
    QStringList r;
    for (const auto& x : f.rules) r << (x.kind ? "m:" : "g:") + x.what;
    return {{"name", f.name}, {"rules", r}};
}

void FilePortal::ask(const QString& kind, const QDBusObjectPath& handle, const QString& app, const QString& parent, const QString& title, const QVariantMap& o, const QDBusMessage& m) {
    const QString id = handle.path();
    auto*         req = new PortalRequest(this);
    req->setObjectName(id);
    QDBusConnection::sessionBus().registerObject(id, req, QDBusConnection::ExportAllSlots);

    auto filters = qdbus_cast<QList<Filter>>(o.value("filters"));
    int  at = -1;
    if (o.contains("current_filter")) {
        const auto c = qdbus_cast<Filter>(o.value("current_filter"));
        for (int i = 0; i < filters.size() && at < 0; i++) if (filters[i].name == c.name) at = i;
        if (at < 0) { filters.prepend(c); at = 0; }
    }
    QVariantList fl, cl;
    for (const auto& f : filters) fl << filterMap(f);
    for (const auto& c : qdbus_cast<QList<Choice>>(o.value("choices"))) {
        QVariantList ol;
        for (const auto& x : c.options) ol << QVariantMap{{"value", x.id}, {"label", x.label}};
        cl << QVariantMap{{"id", c.id}, {"label", c.label}, {"options", ol}, {"value", c.value}};
    }
    QStringList files;
    for (const auto& b : qdbus_cast<QByteArrayList>(o.value("files"))) files << bytes(b);

    m_open.insert(id, {m, filters, kind != "open", req});
    emit request({{"id", id}, {"kind", kind}, {"app", app}, {"parent", parent}, {"title", title}, {"accept", o.value("accept_label").toString()},
                  {"multiple", o.value("multiple").toBool()}, {"directory", o.value("directory").toBool()}, {"filters", fl}, {"filter", at}, {"choices", cl},
                  {"folder", bytes(o.value("current_folder"))}, {"name", o.value("current_name").toString()}, {"file", bytes(o.value("current_file"))}, {"files", files}});
}

void FilePortal::reply(const QString& id, const QStringList& paths, int filter, const QVariantMap& choices) {
    const auto it = m_open.find(id);
    if (it == m_open.end()) return;
    const Open o = *it;
    m_open.erase(it);
    QVariantMap r;
    if (!paths.isEmpty()) {
        QStringList u;
        for (const auto& p : paths) u << QUrl::fromLocalFile(p).toString(QUrl::FullyEncoded);
        r["uris"] = u;
        r["writable"] = true;
        QList<Chosen> c;
        for (auto i = choices.begin(); i != choices.end(); ++i) c << Chosen{i.key(), i.value().toString()};
        r["choices"] = QVariant::fromValue(c);
        if (filter >= 0 && filter < o.filters.size()) r["current_filter"] = QVariant::fromValue(o.filters[filter]);
    }
    auto bus = QDBusConnection::sessionBus();
    bus.send(o.msg.createReply({QVariant::fromValue(uint(paths.isEmpty() ? 1 : 0)), r}));
    bus.unregisterObject(id);
    o.handle->deleteLater();
}
void FilePortal::drop(const QString& id) {
    if (!m_open.contains(id)) return;
    emit closed(id);
    reply(id, {});
}
void FilePortal::attach(QWindow* w, const QString& parent) {
#ifdef HAVE_KWINDOWSYSTEM
    if (w && !parent.isEmpty()) KWindowSystem::setMainWindow(w, parent.section(':', 1));
#else
    Q_UNUSED(w) Q_UNUSED(parent)
#endif
}
#include "portal.moc"
