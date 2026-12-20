import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ConfigPage {
    id: page

    // Code editors that can open a folder over SSH from the command line.
    // Picking one fills in the command, which can then be edited.
    readonly property var editorPresets: [
        {
            text: "VS Code",
            command: "code --remote ssh-remote+{host} {path}"
        },
        {
            text: "VSCodium",
            command: "codium --remote ssh-remote+{host} {path}"
        },
        {
            text: "Cursor",
            command: "cursor --remote ssh-remote+{host} {path}"
        },
        {
            text: "Windsurf",
            command: "windsurf --remote ssh-remote+{host} {path}"
        },
        {
            text: "Zed",
            command: "zed ssh://{host}{path}"
        },
        {
            text: i18n("Custom"),
            command: ""
        }
    ]
    // True once "Custom" is picked, so it stays selected even if the command
    // still matches an editor in the list.
    property bool customEditorChosen: false

    // Selects the editor whose command matches the text field, or Custom.
    function syncEditorChoice() {
        const custom = editorPresets.length - 1;
        const match = editorPresets.findIndex((preset, index) => index < custom && preset.command === page.cfg_editorCommand.trim());
        editorChoice.currentIndex = customEditorChosen || match < 0 ? custom : match;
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
            model: page.editorPresets
            Component.onCompleted: page.syncEditorChoice()
            onActivated: index => {
                page.customEditorChosen = index === page.editorPresets.length - 1;
                if (page.customEditorChosen) {
                    editorCommand.forceActiveFocus();
                } else {
                    editorCommand.text = page.editorPresets[index].command;
                }
            }
        }
        QQC2.TextField {
            id: editorCommand
            Kirigami.FormData.label: i18n("Code editor command:")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            placeholderText: "code --remote ssh-remote+{host} {path}"
            text: page.cfg_editorCommand
            onTextChanged: {
                page.cfg_editorCommand = text;
                page.syncEditorChoice();
            }
        }
        Hint {
            text: i18n("Used by the code editor button. Pick an editor to fill in its command, or choose Custom and type your own. {host} becomes the sandbox's SSH host (NAME.sbx), {name} its name and {path} its workspace folder. Editors that connect over SSH need \"sbx setup ssh\" run once.")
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
