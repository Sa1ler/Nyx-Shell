import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../components"

// Страница «Персонализация»
Flickable {
    id: page

    property var ui: null            // Panel: цвета темы, themeManager, settingsManager, click()

    contentHeight: col.height + 4
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // ============================================================
    //  ОБОИ: текущие обои берутся из конфига демона iriswall
    // ============================================================

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configPath: page.homeDir + "/.config/iriswall/config.toml"

    // Абсолютный путь к текущим обоям или "" (нет конфига / нет строки current)
    property string wallpaper: ""
    readonly property string wallpaperName: page.wallpaper.slice(page.wallpaper.lastIndexOf("/") + 1)

    // Достаёт значение ключа current = "..." (или '...') из TOML.
    // Полноценный парсер не нужен: строка в конфиге одна и демон сам её переписывает.
    function parseCurrent(text) {
        var m = /^\s*current\s*=\s*(?:"((?:[^"\\]|\\.)*)"|'([^']*)')/m.exec(text)
        if (!m)
            return ""
        var p = m[1] !== undefined ? m[1].replace(/\\(.)/g, "$1") : m[2]
        if (p === "~" || p.indexOf("~/") === 0)
            p = page.homeDir + p.slice(1)
        return p.charAt(0) === "/" ? p : ""
    }

    // file:// URL с экранированием пробелов, кириллицы и т.п. в каждом сегменте
    function toUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    FileView {
        id: cfg
        path: page.configPath
        blockLoading: true
        watchChanges: true           // демон переписывает current при каждой смене обоев
        printErrors: false
        onFileChanged: reload()
        onLoaded: page.wallpaper = page.parseCurrent(cfg.text())
    }

    // ============================================================
    //  СОДЕРЖИМОЕ
    // ============================================================

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ---------- шапка с обоями ----------
        Item {
            id: banner
            width: parent.width
            height: 150

            // Подложка и рамка: видны, пока обои не загрузились или их нет
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: page.ui ? page.ui.cSurface : "#1A1F26"
                border.width: 1
                border.color: page.ui ? page.ui.cBorder : "#2A323D"
            }

            Text {
                anchors.centerIn: parent
                visible: page.wallpaper.length === 0 || img.status === Image.Error
                text: "Обои не найдены"
                font.pixelSize: 12
                color: page.ui ? page.ui.cText2 : "#9AA9B9"
            }

            // Маска скругления для картинки
            Rectangle {
                id: bannerMask
                anchors.fill: parent
                radius: 12
                visible: false
                layer.enabled: true
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: bannerMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Image {
                    id: img
                    anchors.fill: parent
                    source: page.wallpaper.length > 0 ? page.toUrl(page.wallpaper) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: 1400      // декодируем в нужном размере, обои бывают 4K+
                    opacity: img.status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuad } }
                }

                // Затемнение снизу под подпись
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 56
                    opacity: img.status === Image.Ready ? 1 : 0
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#00000000" }
                        GradientStop { position: 1.0; color: "#99000000" }
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 14
                    visible: img.status === Image.Ready
                    text: page.wallpaperName
                    font.pixelSize: 12
                    color: "#FFFFFF"
                    opacity: 0.9
                }
            }

            // Рамка поверх картинки
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: "transparent"
                border.width: 1
                border.color: page.ui ? page.ui.cBorder : "#2A323D"
            }
        }
    }
}
