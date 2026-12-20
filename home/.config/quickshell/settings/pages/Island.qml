import QtQuick
import "../components"

// Страница «Остров»
Flickable {
    id: page

    property var ui: null            // Panel: цвета темы, themeManager, settingsManager, click()

    contentHeight: col.height + 4
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: col
        width: parent.width
        spacing: 10

        SettingRow {
            ui: page.ui
            title: "Динамический остров"
            description: "Параметры острова появятся здесь"
        }
    }
}
