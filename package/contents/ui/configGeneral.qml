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
            Kirigami.FormData.label: i18n("Panel appearance")
        }
        QQC2.ComboBox {
            id: panelStyle
            Kirigami.FormData.label: i18n("Panel shows:")
            model: [i18n("Icon with running count"), i18n("Text strip: \"SBX\" and running count")]
        }
        Hint {
            text: i18n("How the widget looks in the panel. Vertical panels always show the icon.")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Count colour:")
            visible: panelStyle.currentIndex === 1
            QQC2.CheckBox {
                id: stripCustomColor
                text: i18n("Use a custom colour")
            }
            KQuickControls.ColorButton {
                id: stripColor
                enabled: stripCustomColor.checked
                dialogTitle: i18n("Running count colour")
            }
        }
        Hint {
            visible: panelStyle.currentIndex === 1
            text: i18n("Otherwise the count uses your colour scheme's positive colour while sandboxes are running.")
        }
        QQC2.CheckBox {
            id: hideWhenIdle
            Kirigami.FormData.label: i18n("When idle:")
            text: i18n("Hide the widget when no sandboxes are running")
        }
        Hint {
            text: i18n("It reappears while you edit the panel, so you can still move or configure it.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Sandbox information")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Refresh every:")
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
        Hint {
            text: i18n("How often the widget checks which sandboxes exist and whether they are running.")
        }
        QQC2.CheckBox {
            id: showResources
            Kirigami.FormData.label: i18n("CPU and memory:")
            text: i18n("Show the CPUs and memory each running sandbox has")
        }
        Hint {
            text: i18n("Checked inside each running sandbox, only while the popup is open.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Programs")
        }
        QQC2.TextField {
            id: sbxPath
            Kirigami.FormData.label: i18n("sbx program:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("The Docker Sandboxes command-line tool. Leave as \"sbx\" unless the widget says it cannot find it; then give the full path that \"type -p sbx\" prints in a terminal.")
        }
        QQC2.TextField {
            id: terminalCommand
            Kirigami.FormData.label: i18n("Terminal command:")
            placeholderText: i18n("Terminal from System Settings")
        }
        Hint {
            text: i18n("Used by the Terminal button. Leave empty to use the terminal chosen in System Settings. Otherwise give the command that opens a program in a new window; the sandbox shell command is added to the end, e.g. \"konsole -e\", \"kitty\" or \"gnome-terminal --\".")
        }
    }
}
