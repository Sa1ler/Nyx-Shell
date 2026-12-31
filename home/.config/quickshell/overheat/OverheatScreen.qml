import QtQuick

FocusScope {
    id: screen

    property var theme: null
    property int temp: 0
    property int coolTemp: 75
    property int limitTemp: 90
    property var history: []
    property string source: ""
    property bool testMode: false
    signal unlockRequested()

    readonly property bool cooled: temp <= coolTemp
    readonly property color accent: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    property color heat: cooled ? accent : temp >= limitTemp ? "#ff4d35" : "#ffa63d"
    Behavior on heat { ColorAnimation { duration: 600 } }

    // Шкала 30…105 °C
    function share(t) { return Math.max(0, Math.min(1, (t - 30) / 75)) }
    property real level: share(temp)
    Behavior on level { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

    focus: true
    Component.onCompleted: forceActiveFocus()

    // Ctrl + U. Без Alt и Shift: их сочетание часто переключает раскладку
    // и комбинация теряется. Скан-код 30 = клавиша U в любой раскладке
    Keys.onPressed: function(event) {
        const isU = event.nativeScanCode === 30 || event.key === Qt.Key_U
        if ((event.modifiers & Qt.ControlModifier) && isU)
            screen.unlockRequested()
        event.accepted = true
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onPressed: screen.forceActiveFocus()
    }

    // Жар поднимается снизу и «дышит», пока устройство горячее
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: parent.height * 0.6
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Qt.alpha(screen.heat, 0.28) }
        }
        SequentialAnimation on opacity {
            running: !screen.cooled
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: 0.45; duration: 1800; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 24

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(screen.height * 0.46, screen.width * 0.7)
            height: width

            // Кольцо из делений: горят до текущей температуры
            Repeater {
                model: 61
                Item {
                    required property int index
                    readonly property bool lit: index / 60 <= screen.level
                    anchors.fill: parent
                    rotation: -135 + index * 4.5
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4
                        height: parent.lit ? 22 : 12
                        radius: 2
                        color: parent.lit ? screen.heat : "#33282c"
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: screen.temp + "°"
                color: "#fbf4f2"
                font.pixelSize: Math.round(parent.height * 0.34)
                font.weight: Font.Light
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: screen.testMode ? "Проверка защиты от перегрева"
                : screen.cooled ? "Устройство остыло" : "Перегрев: " + (screen.source === "GPU" ? "видеокарта" : "процессор")
            color: "#fbf4f2"
            font.pixelSize: 34
            font.weight: Font.DemiBold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: screen.testMode ? "Блокировка снимется сама через 30 секунд"
                : screen.cooled ? "Можно разблокировать и продолжать работу"
                : "Дайте устройству остыть до " + screen.coolTemp + "° и проверьте вентиляцию"
            color: "#b5a5a8"
            font.pixelSize: 18
        }

        // Температура за последние 2 минуты
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 64
            spacing: 3
            Repeater {
                model: screen.history
                Rectangle {
                    required property int modelData
                    anchors.bottom: parent.bottom
                    width: 4
                    radius: 2
                    height: 4 + 60 * screen.share(modelData)
                    color: modelData >= screen.limitTemp ? "#ff4d35"
                         : modelData > screen.coolTemp ? "#ffa63d" : screen.accent
                    opacity: 0.75
                }
            }
        }
    }
}
