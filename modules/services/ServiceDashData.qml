pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Nebula
import QtQuick

Singleton {
    id: root

    property var processes: psProc.processes

    property int _procUsers: 0

    readonly property int historyPoints: 40
    property var cpuHist: []
    property var memHist: []
    property var gpuHist: []
    property var tempHist: []
    property var netDownHist: []
    property var netUpHist: []
    property int _sysUsers: 0

    function retainSystem() {
        if (root._sysUsers++ === 0)
            ServiceSystemInfo.retain()
    }

    function releaseSystem() {
        if (root._sysUsers > 0 && --root._sysUsers === 0)
            ServiceSystemInfo.release()
    }

    function _push(list, v) {
        const out = list.length >= root.historyPoints ? list.slice(list.length - root.historyPoints + 1) : list.slice()
        out.push(v)
        return out
    }

    Timer {
        interval: 4000
        repeat: true
        running: root._sysUsers > 0
        triggeredOnStart: true
        onTriggered: {
            root.cpuHist = root._push(root.cpuHist, ServiceSystemInfo.cpuUsage)
            root.memHist = root._push(root.memHist, ServiceSystemInfo.memUsage)
            root.gpuHist = root._push(root.gpuHist, ServiceSystemInfo.gpuUsage)
            root.tempHist = root._push(root.tempHist, ServiceSystemInfo.cpuTemp)
        }
    }

    Connections {
        target: ServiceSystemInfo
        enabled: root._sysUsers > 0
        function onNetSampled() {
            root.netDownHist = root._push(root.netDownHist, ServiceSystemInfo.netDownloadBps)
            root.netUpHist = root._push(root.netUpHist, ServiceSystemInfo.netUploadBps)
        }
    }

    function retainProcesses() {
        root._procUsers++
    }

    function releaseProcesses() {
        if (root._procUsers > 0)
            root._procUsers--
    }

    property int cores: psProc.cores

    ProcessStats {
        id: psProc
        running: root._procUsers > 0
        interval: 3000
    }
}
