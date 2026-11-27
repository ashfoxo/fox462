// The generated notes' state (modules/services/fox-docs.nix), from
// docs-bar.sh every 10s. StatusItems shows "docs changed" while `notes` has
// any; DocsMenu lists them and copies one on click.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property string state: "none"   // changed | quiet | failed | none
    property var notes: []           // [{ file, title }], changed since last copied
    property string error: ""

    function refresh() {
        list.running = true;
    }
    function copy(file) {
        Quickshell.execDetached([Config.scripts.docs, "copy", file]);
        refreshSoon.restart();
    }

    Process {
        id: list
        command: [Config.scripts.docs, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const notes = [];
                let state = "none", error = "";
                for (const line of text.trim().split("\n")) {
                    const space = line.indexOf(" ");
                    const key = line.slice(0, space), value = line.slice(space + 1);
                    if (key === "state")
                        state = value;
                    else if (key === "error")
                        error = value;
                    else if (key === "note") {
                        const tab = value.indexOf("\t");
                        notes.push({ file: value.slice(0, tab), title: value.slice(tab + 1) });
                    }
                }
                root.state = state;
                root.notes = notes;
                root.error = error;
            }
        }
    }
    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: list.running = true
    }
    Timer {
        id: refreshSoon
        interval: 500
        onTriggered: list.running = true
    }
}
