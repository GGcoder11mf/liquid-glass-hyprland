#pragma once
#include <QAbstractListModel>
#include <QHash>
#include <QProcess>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
struct Proc { int pid = 0, ppid = 0, threads = 0; uint uid = 0; QString name, cmd, user, icon, state; double cpu = 0, mem = 0, read = 0, write = 0, time = 0, gpu = 0; quint64 ticks = 0, rb = 0, wb = 0, start = 0; bool seen = false; };
class SysMon : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active MEMBER m_active WRITE setActive)
    Q_PROPERTY(bool gpu MEMBER m_gpuOn WRITE setGpu)
    Q_PROPERTY(int interval MEMBER m_int WRITE setInterval)
    Q_PROPERTY(QString sortKey MEMBER m_sort WRITE setSort NOTIFY sorted)
    Q_PROPERTY(bool sortDesc MEMBER m_desc WRITE setDesc NOTIFY sorted)
    Q_PROPERTY(QString filter MEMBER m_filter WRITE setFilter NOTIFY sorted)
    Q_PROPERTY(QString scope MEMBER m_scope WRITE setScope NOTIFY sorted)           // mine | all | apps
    Q_PROPERTY(QVariantMap now MEMBER m_now NOTIFY tick)
    Q_PROPERTY(QVariantMap history MEMBER m_hist NOTIFY tick)
    Q_PROPERTY(QVariantMap host MEMBER m_host CONSTANT)
    Q_PROPERTY(int shown READ shown NOTIFY tick)
  public:
    explicit SysMon(QObject* p = nullptr);
    ~SysMon() override;
    int rowCount(const QModelIndex& = {}) const override { return m_rows.size(); }
    QVariant data(const QModelIndex&, int) const override;
    QHash<int, QByteArray> roleNames() const override;
    int shown() const { return m_rows.size(); }
    void setActive(bool v);
    void setGpu(bool v);
    void setInterval(int v) { m_int = v; m_t.setInterval(v); }
    void setSort(const QString& s) { m_sort = s; emit sorted(); arrange(); }
    void setDesc(bool d) { m_desc = d; emit sorted(); arrange(); }
    void setFilter(const QString& f) { m_filter = f; emit sorted(); arrange(); }
    void setScope(const QString& f) { m_scope = f; emit sorted(); arrange(); }
    Q_INVOKABLE QString     kill(int pid, bool force);
    Q_INVOKABLE QVariantMap detail(int pid) const;
    Q_INVOKABLE int         indexOf(int pid) const { for (int i = 0; i < m_rows.size(); i++) if (m_rows[i] == pid) return i; return -1; }
  signals:
    void tick();
    void sorted();
  private:
    void sample();
    void arrange();
    void push(const char* k, double v) { auto l = m_hist[k].toList(); l << v; while (l.size() > 60) l.removeFirst(); m_hist[k] = l; }
    QHash<int, Proc> m_p; QVector<int> m_rows; QTimer m_t; bool m_active = false, m_gpuOn = false, m_desc = true; int m_int = 2000;
    QString m_sort = "cpu", m_filter, m_scope = "mine"; QVariantMap m_now, m_hist, m_host; QVector<QVector<quint64>> m_cpu; quint64 m_rx = 0, m_tx = 0, m_dr = 0, m_dw = 0; qint64 m_at = 0; QProcess* m_smi = nullptr; long m_hz, m_page; int m_cores;
    QHash<QString, QString> m_icons; QHash<uint, QString> m_users;
};
