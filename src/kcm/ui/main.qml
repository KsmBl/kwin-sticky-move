/*
    kwin-sticky-move - System Settings module

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: root

    implicitWidth: Kirigami.Units.gridUnit * 34

    // No anchors: SimpleKCM puts its children in a scroll view and lays them
    // out itself, so anchoring here would collapse the form to nothing.
    Kirigami.FormLayout {
        id: form

        QQC2.CheckBox {
            id: enabledBox
            Kirigami.FormData.label: i18nc("@label", "Sticky move:")
            text: i18nc("@option:check", "Drag stuck windows together")
            checked: kcm.pluginSettings.stickymoveEnabled
            onToggled: kcm.pluginSettings.stickymoveEnabled = checked

            KCM.SettingStateBinding {
                configObject: kcm.pluginSettings
                settingName: "stickymoveEnabled"
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18nc("@info", "Windows whose edges touch move as one group, following the chain: dragging a window that is stuck to a second, which is stuck to a third, moves all three.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.ComboBox {
            id: modifierBox
            Kirigami.FormData.label: i18nc("@label:listbox", "Hold key:")

            textRole: "label"
            valueRole: "key"
            model: [
                { key: "Alt", label: i18nc("@item:inlistbox modifier key", "Alt") },
                { key: "Meta", label: i18nc("@item:inlistbox modifier key", "Meta") },
                { key: "Ctrl", label: i18nc("@item:inlistbox modifier key", "Ctrl") },
                { key: "Shift", label: i18nc("@item:inlistbox modifier key", "Shift") },
            ]
            currentIndex: Math.max(0, indexOfValue(kcm.settings.modifier))
            onActivated: kcm.settings.modifier = currentValue

            KCM.SettingStateBinding {
                configObject: kcm.settings
                settingName: "Modifier"
                extraEnabledConditions: enabledBox.checked && requireModifierBox.checked
            }
        }

        QQC2.CheckBox {
            id: requireModifierBox
            text: i18nc("@option:check", "Only while the key is held")
            checked: kcm.settings.requireModifier
            onToggled: kcm.settings.requireModifier = checked

            KCM.SettingStateBinding {
                configObject: kcm.settings
                settingName: "RequireModifier"
                extraEnabledConditions: enabledBox.checked
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18nc("@info", "Turn this off to move stuck windows together on every drag, without pressing anything.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.SpinBox {
            id: toleranceBox
            Kirigami.FormData.label: i18nc("@label:spinbox", "Edge tolerance:")
            from: 0
            to: 64
            stepSize: 1
            value: kcm.settings.tolerance
            onValueModified: kcm.settings.tolerance = value
            textFromValue: (value, locale) => i18ncp("@item:valuesuffix pixels", "%1 pixel", "%1 pixels", value)
            valueFromText: (text, locale) => parseInt(text, 10)

            KCM.SettingStateBinding {
                configObject: kcm.settings
                settingName: "Tolerance"
                extraEnabledConditions: enabledBox.checked
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18nc("@info", "How far apart two edges may be and still count as stuck.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        QQC2.SpinBox {
            id: overlapBox
            Kirigami.FormData.label: i18nc("@label:spinbox", "Shared edge:")
            from: 0
            to: 512
            stepSize: 1
            value: kcm.settings.minOverlap
            onValueModified: kcm.settings.minOverlap = value
            textFromValue: (value, locale) => i18ncp("@item:valuesuffix pixels", "%1 pixel", "%1 pixels", value)
            valueFromText: (text, locale) => parseInt(text, 10)

            KCM.SettingStateBinding {
                configObject: kcm.settings
                settingName: "MinOverlap"
                extraEnabledConditions: enabledBox.checked
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18nc("@info", "How much of an edge two windows must share, so that windows meeting only at a corner are left alone.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: transitiveBox
            Kirigami.FormData.label: i18nc("@label", "Chains:")
            text: i18nc("@option:check", "Follow windows stuck to the neighbours")
            checked: kcm.settings.transitive
            onToggled: kcm.settings.transitive = checked

            KCM.SettingStateBinding {
                configObject: kcm.settings
                settingName: "Transitive"
                extraEnabledConditions: enabledBox.checked
            }
        }
    }
}
