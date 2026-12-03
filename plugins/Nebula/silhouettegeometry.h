#pragma once

#include <QObject>
#include <QPointF>
#include <QString>
#include <QVariantList>
#include <QtQml/qqml.h>

class SilhouetteGeometry : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QVariantList cur READ cur WRITE setCur NOTIFY curChanged)
    Q_PROPERTY(QVariantList ghost READ ghost WRITE setGhost NOTIFY ghostChanged)
    Q_PROPERTY(qreal cx READ cx WRITE setCx NOTIFY cxChanged)
    Q_PROPERTY(qreal cy READ cy WRITE setCy NOTIFY cyChanged)
    Q_PROPERTY(qreal reach READ reach WRITE setReach NOTIFY reachChanged)
    Q_PROPERTY(int n READ n WRITE setN NOTIFY nChanged)

    Q_PROPERTY(QVariantList points READ points NOTIFY pointsChanged)
    Q_PROPERTY(QString blobPath READ blobPath NOTIFY blobPathChanged)
    Q_PROPERTY(QString ghostPath READ ghostPath NOTIFY ghostPathChanged)
    Q_PROPERTY(QString spokesPath READ spokesPath NOTIFY spokesPathChanged)
    Q_PROPERTY(bool ghostShown READ ghostShown NOTIFY ghostShownChanged)

public:
    explicit SilhouetteGeometry(QObject *parent = nullptr);

    QVariantList cur() const { return m_cur; }
    void setCur(const QVariantList &values);
    QVariantList ghost() const { return m_ghost; }
    void setGhost(const QVariantList &values);
    qreal cx() const { return m_cx; }
    void setCx(qreal value);
    qreal cy() const { return m_cy; }
    void setCy(qreal value);
    qreal reach() const { return m_reach; }
    void setReach(qreal value);
    int n() const { return m_n; }
    void setN(int value);

    QVariantList points() const { return m_points; }
    QString blobPath() const { return m_blobPath; }
    QString ghostPath() const { return m_ghostPath; }
    QString spokesPath() const { return m_spokesPath; }
    bool ghostShown() const { return m_ghostShown; }

    Q_INVOKABLE qreal angle(int index) const;

signals:
    void curChanged();
    void ghostChanged();
    void cxChanged();
    void cyChanged();
    void reachChanged();
    void nChanged();
    void pointsChanged();
    void blobPathChanged();
    void ghostPathChanged();
    void spokesPathChanged();
    void ghostShownChanged();

private:
    QPointF point(int index, qreal value) const;
    QString pathOf(const QVariantList &values) const;
    void rebuild();

    QVariantList m_cur;
    QVariantList m_ghost;
    qreal m_cx = 0;
    qreal m_cy = 0;
    qreal m_reach = 0;
    int m_n = 0;
    QVariantList m_points;
    QString m_blobPath;
    QString m_ghostPath;
    QString m_spokesPath;
    bool m_ghostShown = false;
};
