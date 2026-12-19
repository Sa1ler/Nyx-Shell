import QtQuick
import Quickshell
import Quickshell.Io

// Состояние новогоднего декора. Читается из ~/.config/quickshell/decor.json
// (его пишет `nyx decor ...`), поэтому переживает перезапуск, а изменения файла
// подхватываются на лету без reload.
Scope {
    id: root

    property bool enabled: true      // общий выключатель
    property bool garland: true      // гирлянда на острове
    property bool baubles: true      // игрушки под островом
    property bool workspaces: true   // лампочки вместо точек рабочих столов
    property bool indicators: true   // часы, Wi-Fi и батарея в праздничном стиле

    function apply(text) {
        try {
            var o = JSON.parse(text)
            if (typeof o.enabled === "boolean")    enabled = o.enabled
            if (typeof o.garland === "boolean")    garland = o.garland
            if (typeof o.baubles === "boolean")    baubles = o.baubles
            if (typeof o.workspaces === "boolean") workspaces = o.workspaces
            if (typeof o.indicators === "boolean") indicators = o.indicators
        } catch (e) {
            // файл мог быть записан не до конца — следующее событие исправит
        }
    }

    FileView {
        path: Quickshell.shellPath("../decor.json")
        blockLoading: true          // состояние известно до первого кадра, без «мигания»
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.apply(text())
    }
}
