#pragma once

#include <QObject>
#include <QVariantList>
#include <QVector>
#include <QtQml/qqml.h>

class HistoryRing : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(int capacity READ capacity WRITE setCapacity NOTIFY capacityChanged)
    Q_PROPERTY(QVariantList values READ values NOTIFY valuesChanged)
    Q_PROPERTY(int count READ count NOTIFY valuesChanged)

public:
    explicit HistoryRing(QObject *parent = nullptr);

    int capacity() const { return m_capacity; }
    void setCapacity(int capacity);

    QVariantList values();
    int count() const { return m_samples.size(); }

    Q_INVOKABLE void push(qreal value);
    Q_INVOKABLE void clear();

signals:
    void capacityChanged();
    void valuesChanged();

private:
    void trim();

    int m_capacity = 40;
    QVector<qreal> m_samples;
    QVariantList m_cache;
    bool m_dirty = true;
};
