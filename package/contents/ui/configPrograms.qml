import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import "Editors.js" as Editors

ConfigPage {
    id: page

    // What is installed, from Editors.detect; null until checked.
    property var detected: null
    Component.onCompleted: detector.connectSource("sh -c " + "'" + Editors.detectScript().replace(/'/g, "'\\''") + "'")

    Plasma5Support.DataSource {
        id: detector
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            page.detected = Editors.detect(data["stdout"]);
        }
    }

    // Automatic, then each editor, then Custom. Picking an editor fills in its
    // command, which can then be edited.
    readonly property var editorChoices: {
        const auto = detected === null ? i18n("Automatic") : detected.name ? i18n("Automatic (%1)", detected.name) : i18n("Automatic (none found)");
        const editors = Editors.list.map(editor => ({
                    text: detected === null || detected.names.includes(editor.name) ? editor.name : i18n("%1 (not installed)", editor.name)
                }));
        return [
            {
                text: auto
            }
        ].concat(editors, [
            {
                text: i18n("Custom")
            }
        ]);
    }
    // True once "Custom" is picked, so it stays selected even if the command
    // still matches an editor in the list.
    property bool customEditorChosen: false

    // Selects Automatic when the command is empty, otherwise the editor whose
    // command it is, or Custom.
    function syncEditorChoice() {
        const custom = editorChoices.length - 1;
        const command = page.cfg_editorCommand.trim();
        const editor = Editors.matching(command);
        editorChoice.currentIndex = customEditorChosen ? custom : command === "" ? 0 : editor ? Editors.list.indexOf(editor) + 1 : custom;
    }
    Kirigami.FormLayout {
        QQC2.TextField {
            text: page.cfg_sbxPath
            onTextChanged: page.cfg_sbxPath = text
            Kirigami.FormData.label: i18n("sbx program:")
            placeholderText: "sbx"
        }
        Hint {
            text: i18n("The Docker Sandboxes command-line tool. Leave as \"sbx\" unless the widget says it cannot find it; then give the full path that \"type -p sbx\" prints in a terminal.")
        }
        QQC2.ComboBox {
            id: editorChoice
            Kirigami.FormData.label: i18n("Code editor:")
            textRole: "text"
            model: page.editorChoices
            Component.onCompleted: page.syncEditorChoice()
            onModelChanged: page.syncEditorChoice()
            onActivated: index => {
                page.customEditorChosen = index === page.editorChoices.length - 1;
                if (page.customEditorChosen) {
                    editorCommand.forceActiveFocus();
                } else if (index === 0) {
                    editorCommand.text = "";
                } else {
                    editorCommand.text = Editors.commandFor(Editors.list[index - 1], page.detected ? page.detected.installed : []);
                }
            }
        }
        QQC2.TextField {
            id: editorCommand
            Kirigami.FormData.label: i18n("Code editor command:")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            placeholderText: page.detected && page.detected.command ? page.detected.command : i18n("No code editor found")
            text: page.cfg_editorCommand
            onTextChanged: {
                page.cfg_editorCommand = text;
                page.syncEditorChoice();
            }
        }
        Hint {
            text: i18n("Used by the code editor button. Automatic uses your default text editor if it is one of these, otherwise the first one installed. Pick an editor to fill in its command, or choose Custom and type your own. {host} becomes the sandbox's SSH host (NAME.sbx), {name} its name and {path} its workspace folder. Editors that connect over SSH need \"sbx setup ssh\" run once.")
        }
        QQC2.TextField {
            text: page.cfg_terminalCommand
            onTextChanged: page.cfg_terminalCommand = text
            Kirigami.FormData.label: i18n("Terminal command:")
            placeholderText: i18n("Terminal from System Settings")
        }
        Hint {
            text: i18n("Used by the Terminal button. Leave empty to use the terminal chosen in System Settings. Otherwise give the command that opens a program in a new window; the sandbox shell command is added to the end, e.g. \"konsole -e\", \"kitty\" or \"gnome-terminal --\".")
        }
    }
}
