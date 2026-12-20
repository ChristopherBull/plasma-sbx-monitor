import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls
import org.kde.plasma.components as PlasmaComponents

ConfigPage {
    id: page

    // A panel style to pick: a preview of it on a mock panel, with a radio
    // button underneath. Clicking either selects it.
    component StyleChoice: ColumnLayout {
        id: choice

        required property int styleIndex
        property alias text: radio.text
        default property alias preview: mockPanel.data
        readonly property bool selected: page.cfg_panelStyle === styleIndex

        spacing: Kirigami.Units.smallSpacing

        // Uses the panel's colour set, so the preview follows the colour scheme.
        Rectangle {
            id: mockPanel
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Kirigami.Units.gridUnit * 7
            implicitHeight: Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.smallSpacing
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            border.width: choice.selected ? 2 : 1
            border.color: choice.selected ? page.highlightColour : page.outlineColour
            Accessible.ignored: true

            TapHandler {
                onTapped: page.cfg_panelStyle = choice.styleIndex
            }
        }
        // Not checkable: the binding below keeps it in step with the setting.
        QQC2.RadioButton {
            id: radio
            Layout.alignment: Qt.AlignHCenter
            checkable: false
            checked: choice.selected
            onClicked: page.cfg_panelStyle = choice.styleIndex
        }
    }

    // The settings page's own colours, for the preview outlines.
    readonly property color highlightColour: Kirigami.Theme.highlightColor
    readonly property color outlineColour: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)

    Kirigami.FormLayout {
        RowLayout {
            Kirigami.FormData.label: i18n("Panel shows:")
            spacing: Kirigami.Units.largeSpacing * 2

            StyleChoice {
                styleIndex: 0
                text: i18n("Icon with running count")

                RowLayout {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing
                    // Kirigami.Theme here is the mock panel's colour set, so
                    // "to suit the panel" previews correctly.
                    PanelIcon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        design: page.cfg_iconDesign
                        colours: page.cfg_iconColours
                    }
                    PlasmaComponents.Label {
                        text: "2"
                        textFormat: Text.PlainText
                        font.bold: true
                    }
                }
            }
            StyleChoice {
                styleIndex: 1
                text: i18n("Text strip")

                StripPill {
                    anchors.centerIn: parent
                    value: "2"
                    // Kirigami.Theme here is the mock panel's colour set.
                    valueColor: page.cfg_stripCustomColor ? page.cfg_stripColor : Kirigami.Theme.positiveTextColor
                }
            }
        }
        Hint {
            text: i18n("How the widget looks in the panel, here with two sandboxes running. Vertical panels always show the icon.")
        }
        QQC2.ComboBox {
            id: stripCounts
            Kirigami.FormData.label: i18n("Strip counts:")
            visible: page.cfg_panelStyle === 1 && page.cfg_remoteHosts.length > 0
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "total",
                    text: i18n("All computers together")
                },
                {
                    value: "remote",
                    text: i18n("This computer, and other computers together")
                },
                {
                    value: "each",
                    text: i18n("Each computer")
                },
                {
                    value: "chosen",
                    text: i18n("This computer, and the ones ticked below")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_stripCounts))
            onActivated: page.cfg_stripCounts = currentValue
        }
        ColumnLayout {
            visible: stripCounts.visible && page.cfg_stripCounts === "chosen"
            Repeater {
                model: page.cfg_remoteHosts
                delegate: QQC2.CheckBox {
                    required property string modelData
                    text: modelData
                    checked: page.cfg_stripHosts.includes(modelData)
                    onToggled: page.cfg_stripHosts = checked ? page.cfg_stripHosts.concat([modelData]) : page.cfg_stripHosts.filter(h => h !== modelData)
                }
            }
        }
        // Example of the chosen counts, on a mock panel like the previews above.
        Rectangle {
            visible: stripCounts.visible && page.cfg_stripCounts !== "total"
            implicitWidth: countsPreview.implicitWidth + Kirigami.Units.largeSpacing * 2
            implicitHeight: Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.smallSpacing
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            Accessible.ignored: true

            StripPill {
                id: countsPreview
                readonly property color running: page.cfg_stripCustomColor ? page.cfg_stripColor : Kirigami.Theme.positiveTextColor
                readonly property var names: (page.cfg_stripCounts === "chosen" ? page.cfg_remoteHosts.filter(h => page.cfg_stripHosts.includes(h)) : page.cfg_remoteHosts).map(h => h.replace(/^.*@/, "")).map(h => /^[0-9.]+$/.test(h) || h.includes(":") ? h : h.replace(/\..*$/, ""))
                anchors.centerIn: parent
                value: "1"
                valueColor: running
                extras: page.cfg_stripCounts === "remote" ? [
                    {
                        label: i18nc("Panel strip label for sandboxes on other computers", "SSH"),
                        value: "2",
                        valueColor: running
                    }
                ] : names.map((name, index) => ({
                            label: name,
                            value: String(index === 0 ? 2 : 0),
                            valueColor: index === 0 ? running : Kirigami.Theme.disabledTextColor
                        }))
            }
        }
        QQC2.ComboBox {
            id: iconDesign
            Kirigami.FormData.label: i18n("Icon:")
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "sandbox",
                    text: i18n("Whale in a sandbox")
                },
                {
                    value: "pulse",
                    text: i18n("Whale with a pulse")
                },
                {
                    value: "theme",
                    text: i18n("Docker folder from your icon theme")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_iconDesign))
            onActivated: page.cfg_iconDesign = currentValue
        }
        QQC2.ComboBox {
            id: iconColours
            Kirigami.FormData.label: i18n("Icon colours:")
            // The icon theme's own icon comes in one style only.
            enabled: page.cfg_iconDesign !== "theme"
            textRole: "text"
            valueRole: "value"
            model: [
                {
                    value: "auto",
                    text: i18n("Full colour, light or dark to suit the panel")
                },
                {
                    value: "light",
                    text: i18n("Full colour, light")
                },
                {
                    value: "dark",
                    text: i18n("Full colour, dark")
                },
                {
                    value: "theme",
                    text: i18n("Colours from your colour scheme")
                },
                {
                    value: "monochrome",
                    text: i18n("Monochrome, like other panel icons")
                }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_iconColours))
            onActivated: page.cfg_iconColours = currentValue
        }
        Hint {
            text: i18n("Used by the icon style and on vertical panels. Full colour keeps the icon's own colours; \"to suit the panel\" uses the dark version on a dark panel. Colour scheme uses your accent, background and positive colours. The icon theme's Docker folder has no colour choices.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Count colour:")
            visible: page.cfg_panelStyle === 1
            QQC2.CheckBox {
                text: i18n("Use a custom colour")
                checked: page.cfg_stripCustomColor
                onToggled: page.cfg_stripCustomColor = checked
            }
            KQuickControls.ColorButton {
                enabled: page.cfg_stripCustomColor
                color: page.cfg_stripColor
                onColorChanged: page.cfg_stripColor = color
                dialogTitle: i18n("Running count colour")
            }
        }
        Hint {
            visible: page.cfg_panelStyle === 1
            text: i18n("Otherwise the count uses your colour scheme's positive colour while sandboxes are running.")
        }
        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("When idle:")
            text: i18n("Hide the widget when no sandboxes are running")
            checked: page.cfg_hideWhenIdle
            onToggled: page.cfg_hideWhenIdle = checked
        }
        Hint {
            text: i18n("It reappears while you edit the panel, so you can still move or configure it.")
        }
    }
}
