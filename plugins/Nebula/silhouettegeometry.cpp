#include "silhouettegeometry.h"

#include <algorithm>
#include <cmath>

SilhouetteGeometry::SilhouetteGeometry(QObject *parent)
    : QObject(parent)
{
}

void SilhouetteGeometry::setCur(const QVariantList &values)
{
    if (m_cur == values)
        return;
    m_cur = values;
    emit curChanged();
    rebuild();
}

void SilhouetteGeometry::setGhost(const QVariantList &values)
{
    if (m_ghost == values)
        return;
    m_ghost = values;
    emit ghostChanged();
    rebuild();
}

void SilhouetteGeometry::setCx(qreal value)
{
    if (m_cx == value)
        return;
    m_cx = value;
    emit cxChanged();
    rebuild();
}

void SilhouetteGeometry::setCy(qreal value)
{
    if (m_cy == value)
        return;
    m_cy = value;
    emit cyChanged();
    rebuild();
}

void SilhouetteGeometry::setReach(qreal value)
{
    if (m_reach == value)
        return;
    m_reach = value;
    emit reachChanged();
    rebuild();
}

void SilhouetteGeometry::setN(int value)
{
    if (m_n == value)
        return;
    m_n = value;
    emit nChanged();
    rebuild();
}

qreal SilhouetteGeometry::angle(int index) const
{
    return -M_PI / 2 + index * 2 * M_PI / m_n;
}

QPointF SilhouetteGeometry::point(int index, qreal value) const
{
    const qreal radius = m_reach * (0.2 + 0.8 * std::max<qreal>(0, std::min<qreal>(1.08, value)));
    const qreal a = angle(index);
    return QPointF(m_cx + radius * std::cos(a), m_cy + radius * std::sin(a));
}

QString SilhouetteGeometry::pathOf(const QVariantList &values) const
{
    const int count = values.size();
    if (count < 3)
        return {};

    QList<QPointF> pathPoints;
    pathPoints.reserve(count);
    for (int i = 0; i < count; i++)
        pathPoints.append(point(i, values.at(i).toReal()));

    const auto format = [](qreal value) { return QString::number(value, 'f', 2); };
    QString path = QStringLiteral("M") + format(pathPoints.first().x()) + QLatin1Char(' ') + format(pathPoints.first().y());
    for (int i = 0; i < count; i++) {
        const QPointF &p0 = pathPoints.at((i - 1 + count) % count);
        const QPointF &p1 = pathPoints.at(i);
        const QPointF &p2 = pathPoints.at((i + 1) % count);
        const QPointF &p3 = pathPoints.at((i + 2) % count);
        path += QStringLiteral(" C") + format(p1.x() + (p2.x() - p0.x()) / 6) + QLatin1Char(' ')
            + format(p1.y() + (p2.y() - p0.y()) / 6) + QLatin1Char(' ')
            + format(p2.x() - (p3.x() - p1.x()) / 6) + QLatin1Char(' ')
            + format(p2.y() - (p3.y() - p1.y()) / 6) + QLatin1Char(' ')
            + format(p2.x()) + QLatin1Char(' ') + format(p2.y());
    }
    return path + QStringLiteral(" Z");
}

void SilhouetteGeometry::rebuild()
{
    QVariantList points;
    points.reserve(m_cur.size());
    for (int i = 0; i < m_cur.size(); i++)
        points.append(point(i, m_cur.at(i).toReal()));

    QString spokes;
    for (int i = 0; i < m_n; i++) {
        const qreal a = angle(i);
        spokes += QStringLiteral("M") + QString::number(m_cx + 7 * std::cos(a), 'f', 1) + QLatin1Char(' ')
            + QString::number(m_cy + 7 * std::sin(a), 'f', 1) + QStringLiteral(" L")
            + QString::number(m_cx + m_reach * std::cos(a), 'f', 1) + QLatin1Char(' ')
            + QString::number(m_cy + m_reach * std::sin(a), 'f', 1) + QLatin1Char(' ');
    }

    bool shown = false;
    for (int i = 0; i < m_ghost.size(); i++) {
        const qreal current = i < m_cur.size() ? m_cur.at(i).toReal() : 0;
        if (m_ghost.at(i).toReal() - current > 0.04) {
            shown = true;
            break;
        }
    }

    const QString blob = pathOf(m_cur);
    const QString ghost = pathOf(m_ghost);
    if (m_points != points) {
        m_points = points;
        emit pointsChanged();
    }
    if (m_blobPath != blob) {
        m_blobPath = blob;
        emit blobPathChanged();
    }
    if (m_ghostPath != ghost) {
        m_ghostPath = ghost;
        emit ghostPathChanged();
    }
    if (m_spokesPath != spokes) {
        m_spokesPath = spokes;
        emit spokesPathChanged();
    }
    if (m_ghostShown != shown) {
        m_ghostShown = shown;
        emit ghostShownChanged();
    }
}
