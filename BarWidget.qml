import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: barRoot

    pillClickAction: () => {
        Quickshell.execDetached(["dms", "ipc", "call", "dankNotes", "toggle"]);
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "edit_note"
                size: Math.max(22, Theme.barIconSize(barRoot.barThickness, 2))
                color: Theme.widgetIconColor
            }

        }

    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "edit_note"
                size: Math.max(22, Theme.barIconSize(barRoot.barThickness, 2))
                color: Theme.widgetIconColor
            }

        }

    }

}
