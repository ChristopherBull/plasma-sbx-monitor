import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_pollSeconds: pollSeconds.value
    property alias cfg_showResources: showResources.checked
    property alias cfg_hideWhenIdle: hideWhenIdle.checked
    property alias cfg_panelStyle: panelStyle.currentIndex
    property alias cfg_stripShowCpus: stripShowCpus.checked
    property alias cfg_stripShowMemory: stripShowMemory.checked
    property alias cfg_sbxPath: sbxPath.text
    property alias cfg_terminalCommand: terminalCommand.text

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: pollSeconds
            Kirigami.FormData.label: i18n("Check every (seconds):")
            from: 5
            to: 3600
            stepSize: 5
        }
        QQC2.CheckBox {
            id: showResources
            Kirigami.FormData.label: i18n("Details:")
            text: i18n("Look up CPU and memory allocation of running sandboxes")
        }
        QQC2.ComboBox {
            id: panelStyle
            Kirigami.FormData.label: i18n("Panel style:")
            model: [i18n("Icon and count"), i18n("Summary strip")]
        }
        QQC2.CheckBox {
            id: stripShowCpus
            visible: panelStyle.currentIndex === 1
            enabled: showResources.checked
            text: i18n("Show total allocated CPUs in the strip")
        }
        QQC2.CheckBox {
            id: stripShowMemory
            visible: panelStyle.currentIndex === 1
            enabled: showResources.checked
            text: i18n("Show total allocated memory in the strip")
        }
        QQC2.CheckBox {
            id: hideWhenIdle
            Kirigami.FormData.label: i18n("Panel:")
            text: i18n("Hide when nothing is running (visible again in edit mode)")
        }
        QQC2.TextField {
            id: sbxPath
            Kirigami.FormData.label: i18n("sbx command:")
            placeholderText: "sbx"
        }
        QQC2.TextField {
            id: terminalCommand
            Kirigami.FormData.label: i18n("Terminal:")
            placeholderText: i18n("KDE's default terminal, with -e")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            text: i18n("Leave empty to use the terminal chosen in System Settings. Otherwise give the command that runs a program in a new window; the sandbox shell command is added to the end, e.g. \"konsole -e\", \"kitty\" or \"gnome-terminal --\".")
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.8
        }
    }
}
