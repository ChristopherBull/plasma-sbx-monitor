import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Small explanatory text shown under a setting.
QQC2.Label {
    Layout.maximumWidth: Kirigami.Units.gridUnit * 20
    wrapMode: Text.Wrap
    font: Kirigami.Theme.smallFont
    opacity: 0.8
}
