pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import Quickshell.Widgets
import Quickshell.Wayland
import qs.modules.utils
import qs.modules.settings
import "../components/Bar/BarOps.js" as BarOps
import "./ExecParse.js" as ExecParse

Singleton {
    id: root

    property real scoreThreshold: 0.2
    property var allApplications: DesktopEntries.applications
    property real totalApps: allApplications.values.length
    property list<DesktopEntry> list: []
    readonly property var activeToplevel: ToplevelManager.activeToplevel
    readonly property string focusedAppId: (root.activeToplevel?.appId ?? "").trim().toLowerCase()

    // Prefer exact desktop IDs or startup classes; fuzzy lookup is only safe for non-empty IDs.
    function resolveApp(appId: string): var {
        const id = (appId ?? "").trim();
        if (!id)
            return null;
        const canonicalId = id.toLowerCase();
        const entries = DesktopEntries.applications.values;
        const exact = Array.prototype.find.call(entries, entry => (entry.id ?? "").trim().toLowerCase() === canonicalId) ?? Array.prototype.find.call(entries, entry => (entry.startupClass ?? "").trim().toLowerCase() === canonicalId);
        return exact ?? DesktopEntries.heuristicLookup(id) ?? null;
    }

    function isAppActive(appId: string, toplevels: var): bool {
        const active = root.activeToplevel;
        if (!active)
            return false;
        const id = (appId ?? "").trim().toLowerCase();
        return (toplevels ?? []).some(t => t === active) || (id !== "" && id === root.focusedAppId);
    }

    function _isWine(entry): bool {
        const cmd = entry.command ?? [];
        return cmd.some(p => p === "wine" || p.startsWith("WINEPREFIX="));
    }

    function _dedupe(entries): var {
        const byClass = new Map();
        const rest = [];
        for (const e of entries) {
            const cls = (e.startupClass ?? "").toLowerCase();
            if (cls.length === 0) {
                rest.push(e);
                continue;
            }
            const prev = byClass.get(cls);
            if (!prev || (root._isWine(prev) && !root._isWine(e)))
                byClass.set(cls, e);
        }

        const byName = new Map();
        const kept = [];
        for (const e of Array.from(byClass.values()).concat(rest)) {
            const key = (e.name ?? "").trim().toLowerCase();
            if (key.length === 0) {
                kept.push(e);
                continue;
            }
            const prev = byName.get(key);
            if (prev === undefined) {
                byName.set(key, e);
                kept.push(e);
                continue;
            }
            if (root._isWine(prev) === root._isWine(e)) {
                kept.push(e);
                continue;
            }
            if (root._isWine(e))
                continue;
            byName.set(key, e);
            const i = kept.indexOf(prev);
            if (i >= 0)
                kept[i] = e;
        }
        return kept;
    }

    function rebuildList(): void {
        root.list = root._dedupe(Array.from(DesktopEntries.applications.values)).sort((a, b) => a.name.localeCompare(b.name));
    }
    Component.onCompleted: {
        root.rebuildList();
        // Warm the fuzzy index in the background so the first keystroke is instant
        Qt.callLater(root._ensurePrepared);
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            listRebuild.restart();
        }
    }
    Timer {
        id: listRebuild
        interval: 150
        onTriggered: root.rebuildList()
    }

    readonly property var currentPinnedApps: {
        const d = SettingsConfig.dock?.pinnedApps;
        if (d && (Array.isArray(d) || typeof d.length === "number") && d.length > 0)
            return Array.prototype.slice.call(d);
        return SettingsConfig.general?.pinnedApps ?? [];
    }

    readonly property list<DesktopEntry> pinnedApps: {
        const pins = new Set(root.currentPinnedApps);
        return list.filter(app => !!app && !!app.id && pins.has(app.id));
    }

    readonly property var dockModel: {
        const map = new Map();

        for (const id of root.currentPinnedApps) {
            map.set(id.toLowerCase(), {
                appId: id,
                pinned: true,
                toplevels: []
            });
        }

        for (const toplevel of ToplevelManager.toplevels.values) {
            const appId = toplevel.appId?.toLowerCase() ?? "";
            if (!appId)
                continue;
            if (!map.has(appId))
                map.set(appId, {
                    appId: toplevel.appId,
                    pinned: false,
                    toplevels: []
                });
            map.get(appId).toplevels.push(toplevel);
        }

        return Array.from(map.values());
    }

    property var displayableApps: {
        return allApplications.values.filter(function (app) {
            return !app.runInTerminal;
        });
    }

    property var filteredApps: [...list]
    property string currentSearchText: ""
    property int selectedIndex: 0

    // Warmed eagerly at startup (see Component.onCompleted); falls back to lazy prep
    property var _preppedNames: null

    function _ensurePrepared() {
        if (!_preppedNames)
            _preppedNames = list.map(a => ({
                        name: Fuzzy.prepare(`${a.name} `),
                        entry: a
                    }));
        return _preppedNames;
    }

    // Invalidate cache when app list changes
    onListChanged: _preppedNames = null

    function reset(): void {
        filteredApps = [...list];
    }

    function fuzzyQuery(search: string): var {
        if (root.sloppySearch) {
            const results = list.map(obj => ({
                        entry: obj,
                        score: Levendist.computeScore(obj.name.toLowerCase(), search.toLowerCase())
                    })).filter(item => item.score > root.scoreThreshold).sort((a, b) => b.score - a.score);
            return results.map(item => item.entry);
        }

        return Fuzzy.go(search, _ensurePrepared(), {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry;
        });
    }

    // dockModel holds plain objects, not DesktopEntry, so a launch has to
    // resolve the entry first
    function entryFor(appId: string): var {
        return root.resolveApp(appId);
    }

    function launch(appId: string): bool {
        const entry = root.entryFor(appId);
        if (!entry) {
            console.warn("ServiceApps.launch: no desktop entry for", appId);
            return false;
        }
        root.run(entry);
        return true;
    }

    function _setPinned(nextList) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, {
            pinnedApps: nextList
        });
        if (SettingsConfig.dock) {
            SettingsConfig.dock = Object.assign({}, SettingsConfig.dock, {
                pinnedApps: nextList
            });
        }
    }

    function isPinned(app): bool {
        return root.currentPinnedApps.includes(app.id);
    }

    function pin(app): void {
        if (!root.currentPinnedApps.includes(app.id))
            root._setPinned([...root.currentPinnedApps, app.id]);
    }

    function unpin(app): void {
        root._setPinned(root.currentPinnedApps.filter(id => id !== app.id));
    }

    function togglePin(app): void {
        if (isPinned(app))
            unpin(app);
        else
            pin(app);
    }

    function isPinnedById(appId: string): bool {
        return root.currentPinnedApps.some(id => id.toLowerCase() === appId.toLowerCase());
    }

    function togglePinById(appId: string): void {
        if (isPinnedById(appId))
            root._setPinned(root.currentPinnedApps.filter(id => id.toLowerCase() !== appId.toLowerCase()));
        else
            root._setPinned([...root.currentPinnedApps, appId]);
    }

    function movePin(appId: string, index: int): void {
        root._setPinned(BarOps.movePin(root.currentPinnedApps, appId, index));
    }

    function pinById(appId: string): void {
        if (!isPinnedById(appId))
            togglePinById(appId);
    }

    function unpinById(appId: string): void {
        if (isPinnedById(appId))
            togglePinById(appId);
    }

    property var usage: ({})

    FileView {
        id: usageFile
        path: Paths.stateDir + "/app-usage.json"
        onLoaded: {
            try {
                root.usage = JSON.parse(text()) ?? {};
            } catch (e) {
                root.usage = {};
            }
        }
    }

    Timer {
        id: usageWrite
        interval: 1000
        onTriggered: usageFile.setText(JSON.stringify(root.usage))
    }

    function _commandFor(entry): var {
        const raw = entry.execString ?? "";
        if (raw.trim().length === 0)
            return Array.from(entry.command ?? []);
        try {
            return ExecParse.parseExec(raw, entry);
        } catch (error) {
            console.warn("ServiceApps: cannot parse Exec for", entry.id, error);
            return [];
        }
    }

    function run(entry): void {
        if (!entry)
            return;
        const command = root._commandFor(entry);
        if (command.length === 0) {
            console.warn("ServiceApps.run: empty command for", entry.id);
            return;
        }
        const next = Object.assign({}, root.usage);
        const prev = next[entry.id] ?? {
            count: 0,
            last: 0
        };
        next[entry.id] = {
            count: prev.count + 1,
            last: Date.now()
        };
        root.usage = next;
        usageWrite.restart();
        if (entry.runInTerminal) {
            const term = Quickshell.env("TERMINAL") || "alacritty";
            root._execDetached([term, "-e", ...command], entry.workingDirectory);
            return;
        }
        root._execDetached(command, entry.workingDirectory);
    }

    function _execDetached(command, workingDirectory): void {
        if (!command || command.length === 0)
            return;
        Quickshell.execDetached({
            command: Array.from(command),
            environment: {
                LD_PRELOAD: null
            },
            workingDirectory: workingDirectory ?? ""
        });
    }

    function spawn(command, workingDirectory): void {
        if (!command || command.length === 0)
            return;
        const cleanCmd = Array.from(command)
            .filter(arg => typeof arg === "string" && !arg.match(/^%[fFuUdDnNickvm]$/))
            .map(arg => typeof arg === "string" ? arg.replace(/%[fFuUdDnNickvm]/g, "") : arg);
        root._execDetached(cleanCmd.length > 0 ? cleanCmd : Array.from(command), workingDirectory);
    }

    function byUsage(apps): var {
        const u = root.usage;
        return Array.prototype.slice.call(apps).sort((a, b) => ((u[b.id] ? u[b.id].count : 0) - (u[a.id] ? u[a.id].count : 0)) || a.name.localeCompare(b.name));
    }

    function recent(n: int): var {
        const u = root.usage;
        return root.list.filter(a => !!u[a.id]).sort((a, b) => u[b.id].last - u[a.id].last).slice(0, n);
    }

    function updateSearch(searchText) {
        currentSearchText = searchText;
        selectedIndex = 0;

        if (searchText.length > 0) {
            filteredApps = fuzzyQuery(searchText);
        } else {
            filteredApps = [...list];
        }
    }
}
