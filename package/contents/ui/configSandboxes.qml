import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ConfigPage {
    id: page

    Kirigami.FormLayout {
        QQC2.CheckBox {
            checked: page.cfg_showLocal
            onToggled: page.cfg_showLocal = checked
            Kirigami.FormData.label: i18n("This computer:")
            text: i18n("Show sandboxes running on this computer")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Refresh every:")
            QQC2.SpinBox {
                from: 5
                to: 3600
                stepSize: 5
                value: page.cfg_pollSeconds
                onValueModified: page.cfg_pollSeconds = value
            }
            QQC2.Label {
                text: i18np("second", "seconds", page.cfg_pollSeconds)
            }
        }
        Hint {
            text: i18n("How often the widget checks which sandboxes on this computer exist and whether they are running. Opening the popup also checks, unless the last check was in the past 10 seconds.")
        }
        QQC2.CheckBox {
            checked: page.cfg_showResources
            onToggled: page.cfg_showResources = checked
            Kirigami.FormData.label: i18n("CPU and memory:")
            text: i18n("Show the CPUs and memory each running sandbox has")
        }
        Hint {
            text: i18n("Checked inside each running sandbox, only while the popup is open.")
        }
    }
}
