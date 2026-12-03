pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import Nebula

Singleton {
    id: root

    property string keymap: ""
    readonly property string code: {
        if (root.keymap === "")
            return "—"
        const match = root.keymap.match(/\(([^)]{2})\)/)
        return match ? match[1].toUpperCase() : root.keymap.slice(0, 2).toUpperCase()
    }
    readonly property bool capsLockOn: leds.capsLock

    function switchNext() {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
    }

    Process {
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const keyboards = JSON.parse(text).keyboards ?? []
                    const main = keyboards.find(k => k.main) ?? keyboards[0]
                    if (main)
                        root.keymap = main.active_keymap ?? ""
                } catch (e) {}
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout")
                return
            const separator = event.data.indexOf(",")
            if (separator >= 0)
                root.keymap = event.data.slice(separator + 1)
        }
    }

    KeyboardLeds {
        id: leds
        active: true
        interval: 400
    }
}
