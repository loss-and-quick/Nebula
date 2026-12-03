#include "historyring.h"

#include <algorithm>

HistoryRing::HistoryRing(QObject *parent)
    : QObject(parent)
{
}

void HistoryRing::setCapacity(int capacity)
{
    capacity = std::max(1, capacity);
    if (m_capacity == capacity)
        return;

    m_capacity = capacity;
    this->trim();
    m_dirty = true;
    emit this->capacityChanged();
    emit this->valuesChanged();
}

QVariantList HistoryRing::values()
{
    if (m_dirty) {
        m_cache.clear();
        m_cache.reserve(m_samples.size());
        for (const qreal sample : m_samples)
            m_cache.append(sample);
        m_dirty = false;
    }

    return m_cache;
}

void HistoryRing::push(qreal value)
{
    m_samples.append(value);
    this->trim();
    m_dirty = true;
    emit this->valuesChanged();
}

void HistoryRing::clear()
{
    if (m_samples.isEmpty())
        return;

    m_samples.clear();
    m_dirty = true;
    emit this->valuesChanged();
}

void HistoryRing::trim()
{
    if (m_samples.size() <= m_capacity)
        return;

    m_samples.remove(0, m_samples.size() - m_capacity);
}
