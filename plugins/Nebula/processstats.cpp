#include "processstats.h"

#include <QDir>
#include <QFile>
#include <algorithm>
#include <unistd.h>

namespace {
QByteArray readFile(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
}
}

ProcessStats::ProcessStats(QObject *parent) : QObject(parent), m_cores(std::max(1L, sysconf(_SC_NPROCESSORS_ONLN)))
{
    m_timer.setInterval(3000);
    connect(&m_timer, &QTimer::timeout, this, &ProcessStats::sampleNow);
}

void ProcessStats::setRunning(bool running)
{
    if (running == m_timer.isActive()) return;
    if (running) {
        m_previous.clear();
        m_elapsed.invalidate();
        sampleNow();
        m_timer.start();
    } else {
        m_timer.stop();
    }
    emit runningChanged();
}

void ProcessStats::setInterval(int interval)
{
    interval = std::max(1, interval);
    if (interval == m_timer.interval()) return;
    m_timer.setInterval(interval);
    emit intervalChanged();
}

void ProcessStats::sampleNow()
{
    const qint64 elapsed = m_elapsed.isValid() ? m_elapsed.restart() : (m_elapsed.start(), 0);
    const long hz = sysconf(_SC_CLK_TCK);
    const long pageSize = sysconf(_SC_PAGESIZE);
    quint64 totalMemory = 0;
    const auto memLines = readFile(QStringLiteral("/proc/meminfo")).split('\n');
    for (const auto &line : memLines) {
        if (line.startsWith("MemTotal:")) {
            totalMemory = line.simplified().split(' ').value(1).toULongLong() * 1024;
            break;
        }
    }
    struct Aggregate { double cpu = 0; double mem = 0; };
    QHash<QString, Aggregate> groups;
    QHash<int, Previous> current;
    const auto dirs = QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const auto &dir : dirs) {
        bool ok = false;
        const int pid = dir.toInt(&ok);
        if (!ok || pid <= 0) continue;
        const QString base = QStringLiteral("/proc/") + dir;
        const QByteArray stat = readFile(base + QStringLiteral("/stat"));
        const int open = stat.indexOf('('), close = stat.lastIndexOf(')');
        if (open < 0 || close <= open) continue;
        const auto fields = stat.mid(close + 1).simplified().split(' ');
        if (fields.size() < 22) continue;
        const quint64 ticks = fields[11].toULongLong() + fields[12].toULongLong();
        const quint64 start = fields[19].toULongLong();
        current.insert(pid, {ticks, start});
        const QString name = QString::fromLocal8Bit(stat.mid(open + 1, close - open - 1));
        auto &group = groups[name];
        const auto prev = m_previous.constFind(pid);
        if (prev != m_previous.cend() && prev->start == start && ticks >= prev->ticks && elapsed > 0 && hz > 0)
            group.cpu += 100000.0 * (ticks - prev->ticks) / (double(hz) * elapsed * m_cores);
        const qint64 rss = fields[21].toLongLong();
        if (rss > 0 && pageSize > 0 && totalMemory > 0)
            group.mem += 100.0 * double(rss) * pageSize / totalMemory;
    }
    m_previous = std::move(current);
    m_processes.clear();
    for (auto it = groups.cbegin(); it != groups.cend(); ++it)
        m_processes.append(QVariantMap{{QStringLiteral("name"), it.key()}, {QStringLiteral("cpu"), std::clamp(it->cpu, 0.0, 100.0)}, {QStringLiteral("mem"), std::clamp(it->mem, 0.0, 100.0)}});
    emit sampled();
}
