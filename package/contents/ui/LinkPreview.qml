// The picture or GIF behind a link in a notification. Takes no room until it
// has loaded, so a dead link just leaves the text as it was.
import QtQuick
import "lib/util.js" as U

Item {
    id: lp

    property var media: null          // from U.mediaLink()
    property real maxHeight: 180
    property string source: ""
    readonly property bool ready: !!loader.item && loader.item.status === Image.Ready

    signal clicked()

    // A string, so that unrelated updates of the notification don't reload it.
    readonly property string key: media ? media.src : ""
    onKeyChanged: load()
    Component.onCompleted: load()

    function load() {
        source = "";
        if (!media)
            return;
        if (!media.page) {
            source = media.src;
            return;
        }
        const wanted = media.src;
        const req = new XMLHttpRequest();
        req.onreadystatechange = () => {
            if (req.readyState === XMLHttpRequest.DONE && lp && lp.key === wanted && req.status === 200)
                lp.source = U.pageImage(req.responseText);
        };
        req.open("GET", wanted);
        req.send();
    }

    implicitHeight: ready && width > 0
                    ? Math.min(maxHeight, loader.item.implicitHeight * Math.min(1, width / loader.item.implicitWidth))
                    : 0

    Loader {
        id: loader
        anchors.fill: parent
        active: lp.source !== ""
        sourceComponent: lp.media && lp.media.animated ? moving : still
    }
    Component {
        id: moving
        AnimatedImage {
            source: lp.source
            fillMode: Image.PreserveAspectFit
            horizontalAlignment: Image.AlignLeft
            asynchronous: true
            cache: false
            playing: lp.visible
        }
    }
    Component {
        id: still
        Image {
            source: lp.source
            fillMode: Image.PreserveAspectFit
            horizontalAlignment: Image.AlignLeft
            asynchronous: true
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: lp.ready
        cursorShape: Qt.PointingHandCursor
        onClicked: lp.clicked()
    }
}
