import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Appearance")
        icon: "preferences-desktop-color"
        source: "configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Sandboxes")
        icon: "view-list-details"
        source: "configSandboxes.qml"
    }
    ConfigCategory {
        name: i18n("Other computers")
        icon: "network-server"
        source: "configComputers.qml"
    }
    ConfigCategory {
        name: i18n("Programs")
        icon: "applications-utilities"
        source: "configPrograms.qml"
    }
}
