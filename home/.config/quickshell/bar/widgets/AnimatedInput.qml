import QtQuick

// TextInput с мягким появлением и исчезновением букв
TextInput {
    id: field

    property color letterColor: "#FFFFFF"
    property color accentColor: "#5B9BFF"

    // Сам текст скрыт: его рисуют анимированные буквы ниже.
    // Ввод, курсор и выделение по-прежнему обрабатывает TextInput
    color: preeditText === "" ? "transparent" : field.letterColor
    selectionColor: field.accentColor
    selectedTextColor: "transparent"
    font.pixelSize: 15
    clip: true
    selectByMouse: true

    // Позиции букв задаются вручную: в момент удаления
    // буква должна ещё помнить, где она стояла
    function placeLetters() {
        for (var i = 0; i < letterItems.count; i++) {
            var item = letterItems.itemAt(i)
            if (item) item.x = positionToRectangle(item.pos).x
        }
    }
    onCursorRectangleChanged: Qt.callLater(placeLetters)
    onContentSizeChanged: Qt.callLater(placeLetters)
    onWidthChanged: Qt.callLater(placeLetters)

    // Мягкий курсор: плавно скользит и мигает
    cursorDelegate: Rectangle {
        id: caret
        width: 2
        radius: 1
        color: field.accentColor
        visible: field.cursorVisible

        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

        SequentialAnimation on opacity {
            id: blink
            running: caret.visible
            loops: Animation.Infinite
            PauseAnimation { duration: 450 }
            NumberAnimation { to: 0; duration: 250 }
            PauseAnimation { duration: 150 }
            NumberAnimation { to: 1; duration: 250 }
        }
        // Пока идёт ввод, курсор не гаснет
        Connections {
            target: field
            function onCursorPositionChanged() { caret.opacity = 1; blink.restart() }
        }
    }

    // Меняем в модели только изменившийся участок,
    // чтобы старые буквы не анимировались заново
    function syncLetters() {
        // эмодзи (суррогатные пары) остаются целыми
        var chars = text.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]|[\s\S]/g) || []
        var n = chars.length, m = letters.count
        var head = 0, tail = 0
        while (head < n && head < m && letters.get(head).ch === chars[head]) head++
        while (tail < n - head && tail < m - head
               && letters.get(m - 1 - tail).ch === chars[n - 1 - tail]) tail++
        // Удаляемые буквы оставляют после себя гаснущие копии
        for (var d = head; d < m - tail; d++) {
            var old = letterItems.itemAt(d)
            if (old) ghosts.append({ ch: old.ch, gx: old.x, order: m - tail - 1 - d,
                                     start: old.reveal })
        }
        if (m - head - tail > 0) letters.remove(head, m - head - tail)
        for (var i = head; i < n - tail; i++)
            letters.insert(i, { ch: chars[i], pos: 0, order: i - head })
        var pos = 0
        for (var k = 0; k < n; k++) {
            letters.setProperty(k, "pos", pos)
            pos += chars[k].length
        }
        placeLetters()
    }

    ListModel { id: letters }
    ListModel { id: ghosts }

    // Уходящие буквы: опускаются, уменьшаются и растворяются
    Repeater {
        model: ghosts

        Text {
            id: ghost
            required property int index
            required property string ch
            required property real gx
            required property int order
            required property real start
            property real reveal: start

            x: gx
            y: (1 - reveal) * 8
            height: field.height
            text: ch
            textFormat: Text.PlainText
            font: field.font
            color: field.letterColor
            opacity: reveal
            scale: 0.7 + 0.3 * reveal
            transformOrigin: Item.Bottom

            SequentialAnimation {
                id: vanish
                PauseAnimation { duration: Math.min(ghost.order * 12, 150) }
                NumberAnimation {
                    target: ghost; property: "reveal"; to: 0
                    duration: 220; easing.type: Easing.OutCubic
                }
                ScriptAction { script: ghosts.remove(ghost.index) }
            }
            Component.onCompleted: vanish.start()
        }
    }

    Repeater {
        id: letterItems
        model: letters

        Text {
            id: letter
            required property string ch
            required property int pos
            required property int order

            readonly property bool selected:
                pos >= field.selectionStart && pos < field.selectionEnd
            property real reveal: 0

            y: (1 - reveal) * 6
            height: field.height
            text: ch
            textFormat: Text.PlainText
            font: field.font
            color: selected ? "#000000" : field.letterColor
            opacity: reveal
            scale: 0.7 + 0.3 * reveal
            transformOrigin: Item.Bottom
            visible: field.preeditText === ""

            SequentialAnimation {
                id: appear
                // При вставке строки буквы выходят лёгкой волной
                PauseAnimation { duration: Math.min(letter.order * 18, 250) }
                NumberAnimation {
                    target: letter; property: "reveal"; to: 1
                    duration: 260; easing.type: Easing.OutCubic
                }
            }
            Component.onCompleted: appear.start()
        }
    }

    onTextChanged: syncLetters()
}
