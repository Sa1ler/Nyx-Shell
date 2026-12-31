import QtQuick

// Подложка и содержимое виджета. Одно и то же на столе, в редакторе и в превью
Item {
    id: view
    property var store: null
    property var cfg: null
    readonly property var def: cfg && store ? store.defFor(cfg) : null

    // мягкое появление при запуске и смене вида
    property real intro: 0
    NumberAnimation { id: enterAnim; target: view; property: "intro"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    Component.onCompleted: enterAnim.start()
    // виды плеера живут в одном файле, поэтому смену вида ловим отдельно
    readonly property string variant: cfg?.variant ?? ""
    onVariantChanged: enterAnim.restart()

    Rectangle {
        id: surface
        readonly property real a: view.cfg ? view.cfg.opacity : 0
        readonly property color base: view.store ? view.store.cBg : "black"
        anchors.fill: parent
        opacity: view.intro
        radius: view.cfg ? view.cfg.radius : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Qt.lighter(surface.base, 1.3), surface.a) }
            GradientStop { position: 1; color: Qt.alpha(surface.base, surface.a) }
        }
        border { width: a > 0 ? 1 : 0; color: Qt.alpha(view.store ? view.store.cText : "white", (view.store?.light ? 0.2 : 0.1) * a) }
    }
    Loader {
        id: content
        anchors.fill: parent
        opacity: view.intro
        scale: 0.94 + 0.06 * view.intro
        onSourceChanged: enterAnim.restart()
        source: view.def && view.def.source ? Qt.resolvedUrl(view.def.source) : ""
    }
    Binding { target: content.item; property: "theme"; value: view.store ? view.store.viewTheme : null; when: content.item !== null }
    Binding { target: content.item; property: "config"; value: view.cfg; when: content.item !== null }

    Text {
        anchors.centerIn: parent
        visible: !!view.def && !view.def.source
        text: view.def ? view.def.title : ""
        color: view.store ? view.store.cDim : "gray"
        font.pixelSize: 13
    }
}
