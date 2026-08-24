/*
    kwin-sticky-move - System Settings module

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <KQuickConfigModule>

// Full definitions: moc needs them for the pointer properties below.
#include "stickymovepluginsettings.h"
#include "stickymovesettings.h"

class StickyMoveKcm : public KQuickConfigModule
{
    Q_OBJECT
    Q_PROPERTY(StickyMoveSettings *settings READ settings CONSTANT)
    Q_PROPERTY(StickyMovePluginSettings *pluginSettings READ pluginSettings CONSTANT)

public:
    StickyMoveKcm(QObject *parent, const KPluginMetaData &metaData);

    StickyMoveSettings *settings() const;
    StickyMovePluginSettings *pluginSettings() const;

    void load() override;
    void save() override;
    void defaults() override;

private:
    void updateNeedsSave();

    StickyMoveSettings *m_settings;
    StickyMovePluginSettings *m_pluginSettings;
};
