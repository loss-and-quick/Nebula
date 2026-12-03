#pragma once

#include <QDir>
#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QtQml/qqml.h>

class KeyboardLeds : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(int interval READ interval WRITE setInterval NOTIFY intervalChanged)
    Q_PROPERTY(QString ledsPath READ ledsPath WRITE setLedsPath NOTIFY ledsPathChanged)
    Q_PROPERTY(bool capsLock READ capsLock NOTIFY capsLockChanged)

public:
    explicit KeyboardLeds(QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);

    int interval() const { return m_timer.interval(); }
    void setInterval(int ms);

    QString ledsPath() const { return m_ledsPath; }
    void setLedsPath(const QString &path);

    bool capsLock() const { return m_capsLock; }

    Q_INVOKABLE void poll();

signals:
    void activeChanged();
    void intervalChanged();
    void ledsPathChanged();
    void capsLockChanged();

private:
    QTimer m_timer;
    QDir m_ledsDir;
    QElapsedTimer m_rescanTimer;
    QString m_ledsPath = QStringLiteral("/sys/class/leds");
    QStringList m_ledFiles;
    bool m_active = false;
    bool m_capsLock = false;
};
