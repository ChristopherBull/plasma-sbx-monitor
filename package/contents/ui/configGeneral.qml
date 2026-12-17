import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_pollSeconds: pollSeconds.value
    property alias cfg_showResources: showResources.checked
    property alias cfg_hideWhenIdle: hideWhenIdle.checked
    property alias cfg_sbxPath: sbxPath.text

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
    }
}
