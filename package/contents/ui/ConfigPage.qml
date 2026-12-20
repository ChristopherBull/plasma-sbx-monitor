import QtQuick
import org.kde.kcmutils as KCM

// Base for every settings page. Plasma hands each page all the settings as
// cfg_ properties, and saves the ones the page has, so each page declares them
// all here and changes only its own.
KCM.SimpleKCM {
    property int cfg_pollSeconds
    property int cfg_remotePollSeconds
    property bool cfg_showResources
    property int cfg_panelStyle
    property string cfg_iconDesign
    property string cfg_iconColours
    property bool cfg_stripCustomColor
    property color cfg_stripColor
    property string cfg_stripCounts
    property var cfg_stripHosts: []
    property bool cfg_hideWhenIdle
    property string cfg_terminalCommand
    property string cfg_editorCommand
    property string cfg_sbxPath
    property bool cfg_showLocal
    property var cfg_remoteHosts: []
    property var cfg_addedHosts: []
    property string cfg_remoteSbxPath
    property bool cfg_reuseSshConnections
    // Sort and filter are chosen from the popup's header, not in the settings.
    property string cfg_sortOrder
    property bool cfg_runningFirst
    property string cfg_statusFilter
}
