pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Один плеер и поиск обложки на все медиа-виджеты
Singleton {
    id: root
    property var artCache: ({})
    property int users: 0

    // Показываем тот плеер, что играл последним, даже если поставить на паузу
    property var lastPlaying: null
    readonly property var playingNow: Mpris.players.values.find(p => p.isPlaying) ?? null
    readonly property var player: Mpris.players.values.includes(lastPlaying)
        ? lastPlaying : (Mpris.players.values[0] ?? null)
    onPlayingNowChanged: if (playingNow && !(lastPlaying && lastPlaying.isPlaying)) lastPlaying = playingNow
    Component.onCompleted: { lastPlaying = playingNow; cover = artUrl; songTitle = rawTitle; songArtist = rawArtist }

    // Обложка от плеера; если её нет, а играет YouTube, берём превью ролика
    readonly property string artUrl: {
        if (!player) return ""
        if (player.trackArtUrl) return player.trackArtUrl
        var page = String((player.metadata && player.metadata["xesam:url"]) || "")
        var m = page.match(/(?:youtube\.com\/(?:watch\?(?:.*&)?v=|shorts\/)|youtu\.be\/)([\w-]{11})/)
        return m ? "https://i.ytimg.com/vi/" + m[1] + "/mqdefault.jpg" : foundArt
    }

    // ===== Поиск обложки по названию, если плеер её не передал =====
    property string foundArt: ""
    readonly property string trackKey: player && player.trackTitle && player.trackArtist && !player.trackArtUrl
        ? player.trackArtist + "\n" + player.trackTitle : ""
    onTrackKeyChanged: { foundArt = ""; Qt.callLater(findArt) }

    function norm(t) { return String(t || "").toLowerCase().replace(/ё/g, "е").replace(/\s+/g, " ").trim() }

    // Берём только совпадение и по названию, и по исполнителю, чтобы не показать чужую обложку
    function same(title, artist) {
        var t = norm(player.trackTitle), a = norm(player.trackArtist)
        var ft = norm(title), fa = norm(artist)
        return ft !== "" && fa !== "" && (t.indexOf(ft) >= 0 || ft.indexOf(t) >= 0)
            && (a.indexOf(fa) >= 0 || fa.indexOf(a) >= 0)
    }

    function getJson(url, done) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var data = null
            try { if (xhr.status === 200) data = JSON.parse(xhr.responseText) } catch (e) {}
            if (!data) console.warn("Поиск обложки: ответ", xhr.status, url)
            done(data)
        }
        xhr.open("GET", url)
        xhr.send()
    }

    function findArt() {
        var key = trackKey
        if (key === "") return
        if (artCache[key]) { foundArt = artCache[key]; return }
        var q = encodeURIComponent(player.trackArtist + " " + player.trackTitle)

        // Сначала Яндекс Музыка, если там пусто, то каталог iTunes
        getJson("https://api.music.yandex.net/search?type=track&page=0&text=" + q, data => {
            if (key !== root.trackKey) return      // трек уже сменился
            var list = data?.result?.tracks?.results ?? []
            var hit = list.find(r => r.coverUri && r.artists?.some(a => root.same(r.title, a.name)))
            if (hit) {
                root.foundArt = root.artCache[key] = "https://" + hit.coverUri.replace("%%", "400x400")
                return
            }
            root.getJson("https://itunes.apple.com/search?entity=song&limit=5&term=" + q, res => {
                if (key !== root.trackKey) return
                var r = (res?.results ?? []).find(x => root.same(x.trackName, x.artistName))
                if (r) root.foundArt = root.artCache[key] = r.artworkUrl100.replace("100x100", "600x600")
            })
        })
    }

    function time(sec) {
        var s = Math.max(0, Math.floor(sec))
        var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
        var ss = String(s % 60).padStart(2, "0")
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + ss : m + ":" + ss
    }

    // при перемотке плееры на миг отдают пустые данные: держим прежние, пока пустота не подтвердится
    property string cover: ""
    property string songTitle: ""
    property string songArtist: ""
    readonly property string rawTitle: player?.trackTitle ?? ""
    readonly property string rawArtist: player?.trackArtist ?? ""
    // Chrome сначала отдаёт свой значок, а обложку чуть позже (обе картинки это локальные файлы),
    // поэтому локальный файл принимаем, только когда он перестал меняться
    onArtUrlChanged: {
        artWait.stop()
        if (!artUrl) settle.restart()
        else if (artUrl.startsWith("http")) cover = artUrl
        else artWait.restart()
    }
    Timer { id: artWait; interval: 1300; onTriggered: root.cover = root.artUrl }
    onRawTitleChanged: rawTitle ? songTitle = rawTitle : settle.restart()
    onRawArtistChanged: rawArtist ? songArtist = rawArtist : settle.restart()
    Timer {
        id: settle
        interval: 1200
        onTriggered: { if (!root.artUrl) root.cover = ""; root.songTitle = root.rawTitle; root.songArtist = root.rawArtist }
    }
    readonly property real length: player && player.lengthSupported ? player.length : 0
    readonly property bool canSeek: length > 0 && player.canSeek && player.positionSupported
    readonly property real fraction: length > 0 ? Math.max(0, Math.min(1, player.position / length)) : 0
    function seek(f) { if (canSeek) player.position = Math.max(0, Math.min(1, f)) * length }
    function toggle() { if (player?.canTogglePlaying) player.togglePlaying() }
    function next() { if (player?.canGoNext) player.next() }
    function prev() { if (player?.canGoPrevious) player.previous() }
    function cycle() {
        const all = Mpris.players.values
        if (all.length > 1) lastPlaying = all[(all.indexOf(player) + 1) % all.length]
    }
    Timer {
        interval: 500; repeat: true; triggeredOnStart: true
        running: root.users > 0 && !!root.player && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }
}
