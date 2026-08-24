/*
    kwin-sticky-move - drag snapped windows as a group

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "stickymove.h"

#include <core/rect.h>
#include <input.h>
#include <main.h>
#include <options.h>
#include <window.h>
#include <workspace.h>

#include <KConfigGroup>
#include <KSharedConfig>

#include <QLoggingCategory>

#include <algorithm>
#include <cmath>

Q_LOGGING_CATEGORY(KWIN_STICKYMOVE, "kwin_stickymove", QtWarningMsg)

using namespace KWin;

namespace
{
Qt::KeyboardModifier modifierFromName(const QString &name)
{
    if (name.compare(QLatin1String("Meta"), Qt::CaseInsensitive) == 0) {
        return Qt::MetaModifier;
    }
    if (name.compare(QLatin1String("Ctrl"), Qt::CaseInsensitive) == 0 || name.compare(QLatin1String("Control"), Qt::CaseInsensitive) == 0) {
        return Qt::ControlModifier;
    }
    if (name.compare(QLatin1String("Shift"), Qt::CaseInsensitive) == 0) {
        return Qt::ShiftModifier;
    }
    return Qt::AltModifier;
}
}

StickyMove::StickyMove()
{
    loadConfig();

    // Settings are read live, so tolerance or modifier can be changed without
    // restarting the compositor.
    m_configWatcher = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kwinrc")));
    connect(m_configWatcher.get(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == QLatin1String("StickyMove")) {
            loadConfig();
        }
    });

    // The System Settings module saves through KConfigSkeleton, which does not
    // emit a config-change notification, and then asks KWin to reconfigure. So
    // pick that up as well, otherwise Apply would only take effect at login.
    if (options) {
        connect(options, &Options::configChanged, this, &StickyMove::loadConfig);
    }

    // Plugins are created after the workspace on Wayland, but not necessarily
    // everywhere, so cope with being constructed too early.
    if (Workspace::self()) {
        connectWorkspace();
    } else {
        connect(kwinApp(), &Application::workspaceCreated, this, &StickyMove::connectWorkspace);
    }
}

void StickyMove::connectWorkspace()
{
    Workspace *workspace = Workspace::self();
    if (!workspace) {
        return;
    }

    const QList<Window *> existing = workspace->windows();
    for (Window *window : existing) {
        watchWindow(window);
    }
    connect(workspace, &Workspace::windowAdded, this, &StickyMove::watchWindow);

    qCDebug(KWIN_STICKYMOVE) << "sticky move active, watching" << existing.count() << "windows";
}

void StickyMove::loadConfig()
{
    const KConfigGroup group = KSharedConfig::openConfig(QStringLiteral("kwinrc"))->group(QStringLiteral("StickyMove"));
    m_modifier = modifierFromName(group.readEntry("Modifier", QStringLiteral("Alt")));
    m_tolerance = group.readEntry("Tolerance", 8.0);
    m_minOverlap = group.readEntry("MinOverlap", 1.0);
    m_transitive = group.readEntry("Transitive", true);
    m_requireModifier = group.readEntry("RequireModifier", true);
}

void StickyMove::watchWindow(Window *window)
{
    if (!window) {
        return;
    }
    connect(window, &Window::interactiveMoveResizeStarted, this, [this, window] {
        beginDrag(window);
    });
    connect(window, &Window::interactiveMoveResizeStepped, this, [this](const RectF &geometry) {
        stepDrag(geometry.x(), geometry.y());
    });
    connect(window, &Window::interactiveMoveResizeFinished, this, &StickyMove::endDrag);
}

void StickyMove::beginDrag(Window *leader)
{
    m_followers.clear();

    if (!leader || !leader->isInteractiveMove()) {
        return; // resizing, not moving
    }
    if (m_requireModifier && !input()->keyboardModifiers().testFlag(m_modifier)) {
        return;
    }

    const RectF frame = leader->frameGeometry();
    const QList<Window *> group = stuckTo(leader);
    m_followers.reserve(group.count());
    for (Window *window : group) {
        const RectF followerFrame = window->frameGeometry();
        m_followers.append(Follower{window, QPointF(followerFrame.x() - frame.x(), followerFrame.y() - frame.y())});
    }

    qCDebug(KWIN_STICKYMOVE) << "dragging" << leader->caption() << "with" << m_followers.count() << "stuck windows";
}

void StickyMove::stepDrag(qreal x, qreal y)
{
    for (const Follower &follower : std::as_const(m_followers)) {
        if (follower.window) {
            follower.window->move(QPointF(x + follower.offset.x(), y + follower.offset.y()));
        }
    }
}

void StickyMove::endDrag()
{
    m_followers.clear();
}

bool StickyMove::canFollow(const Window *window) const
{
    return window && !window->isDeleted() && window->isNormalWindow() && !window->isMinimized() && !window->isFullScreen()
        && const_cast<Window *>(window)->isMovable() && window->isOnCurrentDesktop() && window->isOnCurrentActivity()
        && window->maximizeMode() == MaximizeRestore && window->quickTileMode() == QuickTileMode(QuickTileFlag::None);
}

bool StickyMove::touches(const RectF &a, const RectF &b) const
{
    // Shared vertical edge: right of one meets left of the other, and the two
    // actually overlap vertically (otherwise diagonal corners would count).
    const qreal verticalOverlap = std::min(a.bottom(), b.bottom()) - std::max(a.top(), b.top());
    const qreal horizontalOverlap = std::min(a.right(), b.right()) - std::max(a.left(), b.left());

    const bool sideBySide = std::abs(a.right() - b.left()) <= m_tolerance || std::abs(b.right() - a.left()) <= m_tolerance;
    const bool stacked = std::abs(a.bottom() - b.top()) <= m_tolerance || std::abs(b.bottom() - a.top()) <= m_tolerance;

    return (sideBySide && verticalOverlap > m_minOverlap) || (stacked && horizontalOverlap > m_minOverlap);
}

QList<Window *> StickyMove::stuckTo(Window *leader) const
{
    QList<Window *> candidates;
    const QList<Window *> all = Workspace::self()->windows();
    for (Window *window : all) {
        if (window != leader && canFollow(window)) {
            candidates.append(window);
        }
    }

    QList<Window *> group;
    QList<Window *> frontier{leader};
    while (!frontier.isEmpty()) {
        const Window *current = frontier.takeFirst();
        const RectF currentFrame = current->frameGeometry();
        for (int i = candidates.count() - 1; i >= 0; --i) {
            if (touches(currentFrame, candidates.at(i)->frameGeometry())) {
                Window *stuck = candidates.takeAt(i);
                group.append(stuck);
                if (m_transitive) {
                    frontier.append(stuck);
                }
            }
        }
    }
    return group;
}
