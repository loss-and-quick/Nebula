#include "keyboardleds.h"

#include <QFile>

#include <utility>

namespace {
constexpr qint64 RescanIntervalMs = 30000;
}

KeyboardLeds::KeyboardLeds(QObject *parent)
    : QObject(parent)
{
    m_ledsDir.setPath(m_ledsPath);
    m_timer.setInterval(400);
    m_timer.setTimerType(Qt::CoarseTimer);
    connect(&m_timer, &QTimer::timeout, this, &KeyboardLeds::poll);
}

void KeyboardLeds::setActive(bool active)
{
    if (m_active == active)
        return;

    m_active = active;

    if (m_active) {
        this->poll();
        m_timer.start();
    } else {
        m_timer.stop();
    }

    emit activeChanged();
}

void KeyboardLeds::setInterval(int ms)
{
    if (m_timer.interval() == ms)
        return;

    m_timer.setInterval(ms);
    emit intervalChanged();
}

void KeyboardLeds::setLedsPath(const QString &path)
{
    if (m_ledsPath == path)
        return;

    m_ledsPath = path;
    m_ledsDir.setPath(path);
    m_ledFiles.clear();
    emit ledsPathChanged();

    if (m_active)
        this->poll();
}

void KeyboardLeds::poll()
{
    const bool rescan = m_ledFiles.isEmpty() || m_rescanTimer.elapsed() > RescanIntervalMs;

    if (rescan) {
        m_ledFiles.clear();
        m_rescanTimer.start();

        const QStringList leds = m_ledsDir.entryList({QStringLiteral("*::capslock")}, QDir::Dirs);
        for (const QString &led : leds)
            m_ledFiles.append(m_ledsDir.filePath(led + QStringLiteral("/brightness")));
    }

    bool caps = false;
    bool anyReadable = false;

    for (const QString &path : std::as_const(m_ledFiles)) {
        QFile brightness(path);
        if (!brightness.open(QIODevice::ReadOnly))
            continue;

        anyReadable = true;
        if (brightness.readAll().trimmed() != QByteArrayLiteral("0")) {
            caps = true;
            break;
        }
    }

    if (!anyReadable)
        m_ledFiles.clear();

    if (caps == m_capsLock)
        return;

    m_capsLock = caps;
    emit capsLockChanged();
}
