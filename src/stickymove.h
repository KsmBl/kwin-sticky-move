/*
    kwin-sticky-move - drag snapped windows as a group

    A KWin plugin: while the configured modifier is held, moving a window also
    moves every window whose edge is stuck to it.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <plugin.h>

#include <KConfigWatcher>

#include <QList>
#include <QPointF>
#include <QPointer>
#include <Qt>

namespace KWin
{
class RectF;
class Window;
}

class StickyMove : public KWin::Plugin
{
    Q_OBJECT

public:
    StickyMove();

private:
    void connectWorkspace();
    void watchWindow(KWin::Window *window);
    void beginDrag(KWin::Window *leader);
    void stepDrag(qreal x, qreal y);
    void endDrag();
    void loadConfig();

    /*! Every window stuck to the leader, following the chain if transitive. */
    QList<KWin::Window *> stuckTo(KWin::Window *leader) const;
    /*! True when two frames share an edge (within tolerance) and actually overlap along it. */
    bool touches(const KWin::RectF &a, const KWin::RectF &b) const;
    bool canFollow(const KWin::Window *window) const;

    struct Follower
    {
        QPointer<KWin::Window> window;
        QPointF offset;
    };

    QList<Follower> m_followers;
    KConfigWatcher::Ptr m_configWatcher;

    Qt::KeyboardModifier m_modifier = Qt::AltModifier;
    qreal m_tolerance = 8;
    qreal m_minOverlap = 1;
    bool m_transitive = true;
    bool m_requireModifier = true;
};
