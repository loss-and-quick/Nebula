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
    readonly property var cpuHist: cpuSamples.values
    readonly property var memHist: memSamples.values
    readonly property var gpuHist: gpuSamples.values
    readonly property var tempHist: tempSamples.values
    readonly property var netDownHist: netDownSamples.values
    readonly property var netUpHist: netUpSamples.values
    property int _sysUsers: 0

    HistoryRing { id: cpuSamples; capacity: root.historyPoints }
    HistoryRing { id: memSamples; capacity: root.historyPoints }
    HistoryRing { id: gpuSamples; capacity: root.historyPoints }
    HistoryRing { id: tempSamples; capacity: root.historyPoints }
    HistoryRing { id: netDownSamples; capacity: root.historyPoints }
    HistoryRing { id: netUpSamples; capacity: root.historyPoints }

    function retainSystem() {
        if (root._sysUsers++ === 0)
            ServiceSystemInfo.retain()
    }

    function releaseSystem() {
        if (root._sysUsers > 0 && --root._sysUsers === 0)
            ServiceSystemInfo.release()
    }

    Timer {
        interval: 4000
        repeat: true
        running: root._sysUsers > 0
        triggeredOnStart: true
        onTriggered: {
            cpuSamples.push(ServiceSystemInfo.cpuUsage)
            memSamples.push(ServiceSystemInfo.memUsage)
            gpuSamples.push(ServiceSystemInfo.gpuUsage)
            tempSamples.push(ServiceSystemInfo.cpuTemp)
        }
    }

    Connections {
        target: ServiceSystemInfo
        enabled: root._sysUsers > 0
        function onNetSampled() {
            netDownSamples.push(ServiceSystemInfo.netDownloadBps)
            netUpSamples.push(ServiceSystemInfo.netUploadBps)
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
