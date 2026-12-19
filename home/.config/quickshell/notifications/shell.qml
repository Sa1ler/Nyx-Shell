import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

ShellRoot {
    id: shell

    property bool dnd: false
    property int maxVisible: 5
    property int defaultTimeout: 5000      // мс, если приложение не задало своё
    property var store: ({})               // nid -> Notification (для действий)

    ListModel { id: popups }

    SettingsManager { id: settingsMgr }

    ThemeManager {
        id: themeManager
        settingsManager: settingsMgr
        syncSki: false                     // ski синхронизирует bar, второй писатель не нужен
    }

    NotificationTheme {
        id: notifTheme
        theme: themeManager.theme
    }

    function indexOfNid(nid) {
        for (let i = 0; i < popups.count; i++)
            if (popups.get(i).nid === nid) return i
        return -1
    }

    function timeoutFor(n) {
        if (n.urgency === NotificationUrgency.Critical) return 0   // критические не гаснут сами
        return n.expireTimeout > 0 ? n.expireTimeout * 1000 : defaultTimeout
    }

    // в модели храним только короткие строки, тяжёлые данные не копим
    function fill(n) {
        return {
            nid: n.id,
            appName: String(n.appName ?? "").slice(0, 48),
            appIcon: String(n.appIcon ?? ""),
            desktopEntry: String(n.desktopEntry ?? ""),
            summary: String(n.summary ?? "").slice(0, 200),
            body: String(n.body ?? "").slice(0, 600),
            image: String(n.image ?? ""),
            urgency: n.urgency,
            timeout: timeoutFor(n),
            closing: false
        }
    }

    function push(n) {
        if (dnd && n.urgency !== NotificationUrgency.Critical) return

        n.tracked = true
        const nid = n.id
        store[nid] = n

        const i = indexOfNid(nid)
        if (i >= 0) {                       // приложение обновило уведомление
            if (!popups.get(i).closing) popups.set(i, fill(n))
            return
        }

        n.closed.connect(() => shell.drop(nid, false))
        popups.insert(0, fill(n))

        // лишние старые карточки закрываем (уже закрывающиеся не считаем)
        let active = 0
        for (let k = 0; k < popups.count; k++) {
            const row = popups.get(k)
            if (row.closing) continue
            if (++active > maxVisible) drop(row.nid, true)
        }
    }

    // Начать закрытие: карточка сама доиграет анимацию выхода
    // и только потом попросит удалить строку (finalize).
    // notify=true -> сообщить приложению, что закрыли мы
    function drop(nid, notify) {
        const i = indexOfNid(nid)
        if (i >= 0 && !popups.get(i).closing)
            popups.setProperty(i, "closing", true)
        const n = store[nid]
        delete store[nid]
        if (n && notify) n.dismiss()
    }

    // Окончательное удаление строки после анимации
    function finalize(nid) {
        const i = indexOfNid(nid)
        if (i >= 0) popups.remove(i)
    }

    function clearAll() {
        const ids = []
        for (let i = 0; i < popups.count; i++) {
            const row = popups.get(i)
            if (!row.closing) ids.push(row.nid)
        }
        for (const id of ids) drop(id, true)
    }

    NotificationServer {
        keepOnReload: false
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: n => shell.push(n)
    }

    IpcHandler {
        target: "notifications"
        function toggleDnd(): void { shell.dnd = !shell.dnd }
        function setDnd(on: bool): void { shell.dnd = on }
        function clear(): void { shell.clearAll() }
        function status(): string { return shell.dnd ? "dnd" : "on" }
    }

    // Окно существует только пока есть что показывать и размером ровно с карточки.
    PanelWindow {
        id: win

        property real winH: 0
        readonly property real wantH: list.contentHeight > 0 ? list.contentHeight + 36 : 0

        // растём сразу, сжимаемся после окончания анимаций
        onWantHChanged: {
            if (wantH >= winH) { shrink.stop(); winH = wantH }
            else shrink.restart()
        }
        Timer {
            id: shrink
            interval: 400
            onTriggered: win.winH = win.wantH
        }

        visible: popups.count > 0 || shrink.running
        anchors { top: true; right: true }
        implicitWidth: 380
        implicitHeight: Math.max(winH, 1)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "nyx-notifications"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region { item: list }

        ListView {
            id: list
            anchors { top: parent.top; right: parent.right; topMargin: 18; rightMargin: 14 }
            width: 360
            height: contentHeight
            interactive: false
            spacing: 0                       // промежуток внутри самой карточки, чтобы он схлопывался плавно
            model: popups

            delegate: NotificationCard {
                width: list.width
                ui: notifTheme
                actions: shell.store[nid] ? shell.store[nid].actions : []
                onDismissRequested: shell.drop(nid, true)
                onRemoved: shell.finalize(nid)
            }

            // появление: выезд справа + лёгкий рост с «пружинкой»
            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; from: 400; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                    NumberAnimation { property: "scale"; from: 0.92; to: 1.0; duration: 400; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
                }
            }
            // при вставке новой карточки остальные плавно уступают место
            displaced: Transition {
                NumberAnimation { properties: "y"; duration: 320; easing.type: Easing.OutCubic }
            }
            // remove-перехода нет: выход целиком играет сама карточка
        }
    }
}