import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

KCM.SimpleKCM {
    property alias cfg_panelStyle: panelStyle.currentIndex
    property alias cfg_stripCustomColor: stripCustomColor.checked
    property alias cfg_stripColor: stripColor.color
    property alias cfg_hideWhenIdle: hideWhenIdle.checked
    property alias cfg_pollSeconds: pollSeconds.value
    property alias cfg_showResources: showResources.checked
    property alias cfg_sbxPath: sbxPath.text
    property alias cfg_terminalCommand: terminalCommand.text

    // Small explanatory text shown under a setting.
    component Hint: QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.8
    }

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Panel")
        }
        QQC2.ComboBox {
            id: panelStyle
            Kirigami.FormData.label: i18n("Show:")
            model: [i18n("Icon and count"), i18n("Summary strip")]
        }
        Hint {
            text: i18n("Vertical panels always show the icon.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Running count colour:")
            visible: panelStyle.currentIndex === 1
            QQC2.CheckBox {
                id: stripCustomColor
                text: i18n("Custom")
            }
            KQuickControls.ColorButton {
                id: stripColor
                enabled: stripCustomColor.checked
                dialogTitle: i18n("Running count colour")
            }
        }
        QQC2.CheckBox {
            id: hideWhenIdle
            Kirigami.FormData.label: i18n("Visibility:")
            text: i18n("Hide when nothing is running")
        }
        Hint {
            text: i18n("The widget reappears while you edit the panel.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Updates")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Check every:")
            QQC2.SpinBox {
                id: pollSeconds
                from: 5
                to: 3600
                stepSize: 5
            }
            QQC2.Label {
                text: i18np("second", "seconds", pollSeconds.value)
            }
        }
        QQC2.CheckBox {
            id: showResources
            Kirigami.FormData.label: i18n("Details:")
            text: i18n("Show CPUs and memory of running sandboxes")
        }
        Hint {
            text: i18n("Looked up only while the popup is open.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Commands")
        }
        QQC2.TextField {
            id: sbxPath
            Kirigami.FormData.label: i18n("sbx command:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("Give a full path if Plasma cannot find sbx.")
        }
        QQC2.TextField {
            id: terminalCommand
            Kirigami.FormData.label: i18n("Terminal:")
            placeholderText: i18n("Terminal from System Settings")
        }
        Hint {
            text: i18n("Leave empty to use the terminal chosen in System Settings. Otherwise give the command that opens a program in a new window; the sandbox shell command is added to the end, e.g. \"konsole -e\", \"kitty\" or \"gnome-terminal --\".")
        }
    }
}
