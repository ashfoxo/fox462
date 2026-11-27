// Dropdown for Docs: the notes that changed since you last copied them, by
// title. Clicking one copies its Markdown; paste it over the note with the
// same title in Standard Notes.
import QtQuick
import Quickshell

Dropdown {
    id: menu

    required property var docs
    readonly property var c: Config.colors
    readonly property bool failed: docs.state === "failed"

    onVisibleChanged: {
        if (visible)
            docs.refresh();
    }

    MenuHeader {
        icon: "\u{F0219}"
        title: "docs"

        BarText {
            text: menu.failed ? "● failed" : "● changed"
            color: menu.c.dim
        }
    }

    ErrorBox {
        visible: menu.failed
        text: menu.docs.error
    }

    BarText {
        visible: !menu.failed
        text: "copy one, then paste over its note"
        color: menu.c.faint
    }

    Column {
        visible: !menu.failed
        width: parent.width

        Repeater {
            model: menu.docs.notes

            ListRow {
                required property var modelData
                icon: "\u{F0219}"
                text: modelData.title
                note: "copy"
                onClicked: {
                    menu.docs.copy(modelData.file);
                    Osd.show("\u{F018F}", "copied", -1);
                    menu.dismissed();
                }
            }
        }
    }
}
