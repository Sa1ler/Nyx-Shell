import QtQuick

// Карточка-строка настройки: слева заголовок и описание, справа элемент управления
// (всё, что вложено в SettingRow, попадает в правый слот).
Rectangle {
    id: row

    property var ui: null            // Panel (цвета темы)
    property string title: ""
    property string description: ""
    default property alias control: controlSlot.data

    width: parent ? parent.width : 0
    height: 56
    radius: 10
    color: row.ui ? row.ui.cSurface : "#1A1F26"
    border.width: 1
    border.color: row.ui ? row.ui.cBorder : "#2A323D"

    Column {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.right: controlSlot.left
        anchors.rightMargin: 12
        spacing: 2

        Text {
            width: parent.width
            text: row.title
            font.pixelSize: 13
            color: row.ui ? row.ui.cText : "#F0F4F8"
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: row.description.length > 0
            text: row.description
            font.pixelSize: 11
            color: row.ui ? row.ui.cText2 : "#9AA9B9"
            elide: Text.ElideRight
        }
    }

    Item {
        id: controlSlot
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 16
        width: childrenRect.width
        height: childrenRect.height
    }
}
