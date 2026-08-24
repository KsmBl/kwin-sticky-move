/*
    kwin-sticky-move - System Settings module

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "kcm.h"

#include <KPluginFactory>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QQmlEngine>

K_PLUGIN_CLASS_WITH_JSON(StickyMoveKcm, "kcm_stickymove.json")

namespace
{
const QString s_pluginName = QStringLiteral("stickymove");

void callKWin(const QString &path, const QString &interface, const QString &method, const QVariantList &arguments = {})
{
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), path, interface, method);
    if (!arguments.isEmpty()) {
        message.setArguments(arguments);
    }
    QDBusConnection::sessionBus().asyncCall(message);
}
}

StickyMoveKcm::StickyMoveKcm(QObject *parent, const KPluginMetaData &metaData)
    : KQuickConfigModule(parent, metaData)
    , m_settings(new StickyMoveSettings(this))
    , m_pluginSettings(new StickyMovePluginSettings(this))
{
    qmlRegisterAnonymousType<StickyMoveSettings>("org.kde.kwin.stickymove", 1);
    qmlRegisterAnonymousType<StickyMovePluginSettings>("org.kde.kwin.stickymove", 1);

    connect(m_settings, &StickyMoveSettings::ModifierChanged, this, &StickyMoveKcm::updateNeedsSave);
    connect(m_settings, &StickyMoveSettings::RequireModifierChanged, this, &StickyMoveKcm::updateNeedsSave);
    connect(m_settings, &StickyMoveSettings::ToleranceChanged, this, &StickyMoveKcm::updateNeedsSave);
    connect(m_settings, &StickyMoveSettings::MinOverlapChanged, this, &StickyMoveKcm::updateNeedsSave);
    connect(m_settings, &StickyMoveSettings::TransitiveChanged, this, &StickyMoveKcm::updateNeedsSave);
    connect(m_pluginSettings, &StickyMovePluginSettings::stickymoveEnabledChanged, this, &StickyMoveKcm::updateNeedsSave);
}

StickyMoveSettings *StickyMoveKcm::settings() const
{
    return m_settings;
}

StickyMovePluginSettings *StickyMoveKcm::pluginSettings() const
{
    return m_pluginSettings;
}

void StickyMoveKcm::load()
{
    m_settings->load();
    m_pluginSettings->load();
    updateNeedsSave();
}

void StickyMoveKcm::save()
{
    const bool enabled = m_pluginSettings->stickymoveEnabled();

    m_settings->save();
    m_pluginSettings->save();
    setNeedsSave(false);

    // Tell the running compositor to re-read kwinrc, and make the plugin match
    // the checkbox right away instead of at the next login.
    callKWin(QStringLiteral("/KWin"), QStringLiteral("org.kde.KWin"), QStringLiteral("reconfigure"));
    callKWin(QStringLiteral("/Plugins"),
             QStringLiteral("org.kde.KWin.Plugins"),
             enabled ? QStringLiteral("LoadPlugin") : QStringLiteral("UnloadPlugin"),
             {s_pluginName});
}

void StickyMoveKcm::defaults()
{
    m_settings->setDefaults();
    m_pluginSettings->setDefaults();
    updateNeedsSave();
}

void StickyMoveKcm::updateNeedsSave()
{
    setNeedsSave(m_settings->isSaveNeeded() || m_pluginSettings->isSaveNeeded());
    setRepresentsDefaults(m_settings->isDefaults() && m_pluginSettings->isDefaults());
}

#include "kcm.moc"
