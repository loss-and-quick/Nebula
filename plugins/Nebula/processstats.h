#pragma once

#include <QObject>
#include <QHash>
#include <QElapsedTimer>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqml.h>

class ProcessStats : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList processes READ processes NOTIFY sampled)
    Q_PROPERTY(int cores READ cores CONSTANT)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(int interval READ interval WRITE setInterval NOTIFY intervalChanged)
public:
    explicit ProcessStats(QObject *parent = nullptr);
    QVariantList processes() const { return m_processes; }
    int cores() const { return m_cores; }
    bool running() const { return m_timer.isActive(); }
    void setRunning(bool running);
    int interval() const { return m_timer.interval(); }
    void setInterval(int interval);
    Q_INVOKABLE void sampleNow();
signals:
    void sampled();
    void runningChanged();
    void intervalChanged();
private:
    struct Previous { quint64 ticks; quint64 start; };
    QHash<int, Previous> m_previous;
    QElapsedTimer m_elapsed;
    QTimer m_timer;
    QVariantList m_processes;
    int m_cores;
};
