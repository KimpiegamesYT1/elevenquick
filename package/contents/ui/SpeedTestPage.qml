// Speed test sub-page: a live speedometer gauge driving Cloudflare's public
// speed endpoints through code/speedtest.py. Progress comes from a small file
// the script rewrites while it runs, polled only while a test is active.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import "backends"
import "lib/util.js" as U

ColumnLayout {
    id: pg

    property var qs
    spacing: Kirigami.Units.smallSpacing

    // idle -> latency -> download -> upload -> done / error
    property string phase: "idle"
    property bool running: false
    property real pingMs: -1
    property real downMbps: -1
    property real upMbps: -1
    property real gaugeSpeed: 0
    property real shownSpeed: 0
    property real spin: 0
    property string statusText: ""
    property string progFile: ""
    property int runToken: 0
    property bool done: false

    Exec { id: exec }
    function shCmd(cmd, cb) { exec.run(cmd, cb); }

    Behavior on gaugeSpeed {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    readonly property real gaugeFraction: {
        if (phase === "latency" || phase === "idle" || phase === "error")
            return 0;
        const s = Math.max(0, gaugeSpeed);
        return Math.min(1, Math.log(1 + s) / Math.log(1001));
    }
    readonly property string centerValue: {
        if (phase === "latency")
            return pingMs >= 0 ? Math.round(pingMs).toString() : "…";
        if (phase === "idle" || phase === "error")
            return "—";
        if (shownSpeed < 0.5)
            return "0";
        return Math.round(shownSpeed).toString();
    }
    readonly property string centerUnit: phase === "latency" ? "ms" : "Mbps"
    readonly property string phaseLabel: phase === "latency" ? i18n("Measuring latency…")
                                         : phase === "download" ? i18n("Testing download…")
                                         : phase === "upload" ? i18n("Testing upload…")
                                         : phase === "done" ? i18n("Test complete")
                                         : phase === "error" ? i18n("Test failed")
                                         : i18n("Ready when you are")
    readonly property string locationLabel: i18n("Roubaix, France")
    readonly property real highlightFade: Math.min(1, Math.min(Math.max(0, spin), Math.max(0, 270 - spin)) / 45)

    function fmt(v, unit, decimals) {
        if (v < 0)
            return "—";
        return (decimals > 0 ? v.toFixed(decimals) : Math.round(v).toString()) + " " + unit;
    }
    function bigValue(v) {
        if (v < 0)
            return "—";
        return Math.round(v).toString();
    }
    function num(s, fallback) {
        const v = parseFloat(s);
        return isNaN(v) ? fallback : v;
    }

    function startTest() {
        if (running)
            return;
        const token = ++runToken;
        progFile = "/tmp/elevenquick-speedtest-" + Date.now() + "-" + token + ".progress";
        pingMs = -1;
        downMbps = -1;
        upMbps = -1;
        gaugeSpeed = 0;
        shownSpeed = 0;
        statusText = "";
        done = false;
        phase = "latency";
        running = true;
        const file = progFile;
        shCmd("sh " + qs.q(qs.scriptPath) + " speedtest " + qs.q(file), (out, code) => {
            if (token !== pg.runToken)
                return;
            pg.running = false;
            const r = U.parseKv(out);
            if (r.ok === "1") {
                pg.pingMs = pg.num(r.ping, -1);
                pg.downMbps = pg.num(r.down, -1);
                pg.upMbps = pg.num(r.up, -1);
                pg.done = true;
                pg.phase = "done";
                pg.gaugeSpeed = pg.downMbps >= 0 ? pg.downMbps
                              : pg.upMbps >= 0 ? pg.upMbps : 0;
                pg.shownSpeed = pg.gaugeSpeed;
            } else {
                pg.phase = "error";
                pg.shownSpeed = 0;
                pg.statusText = r.error === "nopython"
                    ? i18n("Python 3 is required for the speedtest.")
                    : i18n("Could not reach the speed test server. Check your connection.");
            }
            shCmd("rm -f " + pg.qs.q(file) + " " + pg.qs.q(file + ".stop"));
        });
    }

    Timer {
        interval: 160
        repeat: true
        running: pg.running
        onTriggered: {
            const token = pg.runToken;
            const file = pg.progFile;
            exec.run("cat " + pg.qs.q(file) + " 2>/dev/null", out => {
                if (!pg.running || token !== pg.runToken)
                    return;
                const r = U.parseKv(out);
                if (!r.phase)
                    return;
                if (r.phase === "latency") {
                    pg.phase = "latency";
                    if (r.ping !== undefined && r.ping !== "")
                        pg.pingMs = pg.num(r.ping, -1);
                } else if (r.phase === "download") {
                    pg.phase = "download";
                    if (r.ping !== undefined && r.ping !== "")
                        pg.pingMs = pg.num(r.ping, -1);
                    pg.gaugeSpeed = pg.num(r.speed, 0);
                    pg.downMbps = pg.num(r.speed, 0);
                } else if (r.phase === "upload") {
                    pg.phase = "upload";
                    if (r.ping !== undefined && r.ping !== "")
                        pg.pingMs = pg.num(r.ping, -1);
                    if (r.down !== undefined && r.down !== "")
                        pg.downMbps = pg.num(r.down, -1);
                    pg.gaugeSpeed = pg.num(r.speed, 0);
                    pg.upMbps = pg.num(r.speed, 0);
                }
            });
        }
    }

    // The gauge itself runs at the compositor's refresh rate; only the big
    // number is sampled at 20 Hz so text layout never steals frames.
    Timer {
        interval: 50
        repeat: true
        running: pg.running
        onTriggered: pg.shownSpeed = pg.gaugeSpeed
    }

    NumberAnimation on spin {
        running: pg.running
        loops: Animation.Infinite
        from: 0
        to: 270
        duration: 1800
        easing.type: Easing.Linear
    }

    function stopTest() {
        if (!running)
            return;
        runToken++;
        running = false;
        qs.run("touch " + qs.q(progFile + ".stop"));
    }
    function stopAndLeave() {
        stopTest();
        qs.page = "";
    }
    Component.onDestruction: stopTest()
    // Clicking outside closes the popup (expanded=false) or changes the page:
    // a running test must stop, not keep downloading in the background.
    Connections {
        target: pg.qs
        function onExpandedChanged() { if (!pg.qs.expanded) pg.stopTest(); }
        function onPageChanged() { if (pg.qs.page !== "speedtest") pg.stopTest(); }
    }

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Speedtest")
        showSwitch: false
        onBack: pg.stopAndLeave()
    }

    PC3.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        opacity: 0.75
        font: Kirigami.Theme.smallFont
        text: pg.phaseLabel
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    // While testing: the gauge; when finished: a clean result overview.
    Item {
        id: mainArea
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 115
        Layout.preferredHeight: 170

        Item {
            id: gaugeWrap
            anchors.fill: parent
            visible: opacity > 0.01
            opacity: pg.done ? 0 : 1
            scale: pg.done ? 0.94 : 1
            transformOrigin: Item.Center
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // ---- Speedometer gauge
        // One MSAA layer at the window's real DPR: crisp arcs/ticks and only a
        // handful of simple shapes to redraw, so it stays smooth.
        Item {
            id: gauge
            anchors.fill: parent
            layer.enabled: true
            layer.samples: 4
            layer.smooth: true

        readonly property real startAngle: 135
        readonly property real sweepAngle: 270
        readonly property real radius: Math.max(0, Math.min(width * 0.34, (height - 16) / 1.71))
        readonly property real cx: width / 2
        // Centre the 270° arc vertically, whether width or height limits it.
        readonly property real cy: height / 2 + radius * 0.1465
        readonly property real angle: startAngle + pg.gaugeFraction * sweepAngle
        readonly property real angleRad: angle * Math.PI / 180

        Shape {
            anchors.fill: parent
            antialiasing: true

            // Track
            ShapePath {
                strokeColor: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                     Kirigami.Theme.textColor.b, 0.12)
                strokeWidth: 9
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: gauge.cx
                    centerY: gauge.cy
                    radiusX: gauge.radius
                    radiusY: gauge.radius
                    startAngle: gauge.startAngle
                    sweepAngle: gauge.sweepAngle
                }
            }

            // Active arc
            ShapePath {
                strokeColor: pg.gaugeFraction > 0.002
                             ? Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 1)
                             : "transparent"
                strokeWidth: 9
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: gauge.cx
                    centerY: gauge.cy
                    radiusX: gauge.radius
                    radiusY: gauge.radius
                    startAngle: gauge.startAngle
                    sweepAngle: Math.max(0.01, gauge.sweepAngle * pg.gaugeFraction)
                }
            }
        }

        // Moving scan highlight: fixed arc rotated by transform, no path rebuild.
        Item {
            anchors.fill: parent
            visible: pg.running && pg.highlightFade > 0.001
            opacity: pg.running ? pg.highlightFade : 0
            transform: Rotation {
                origin.x: gauge.cx
                origin.y: gauge.cy
                angle: pg.spin
            }
            Shape {
                anchors.fill: parent
                antialiasing: true
                ShapePath {
                    strokeColor: Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.4)
                    strokeWidth: 9
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: gauge.cx
                        centerY: gauge.cy
                        radiusX: gauge.radius
                        radiusY: gauge.radius
                        startAngle: gauge.startAngle
                        sweepAngle: 45
                    }
                }
            }
        }

        // Ticks (static, rotated by transform)
        Repeater {
            model: 41
            Item {
                x: gauge.cx
                y: gauge.cy
                width: 0
                height: 0
                readonly property bool major: index % 5 === 0
                rotation: gauge.startAngle + (index / 40) * gauge.sweepAngle + 90
                Rectangle {
                    width: parent.major ? 2 : 1.2
                    height: parent.major ? 6 : 4
                    radius: width / 2
                    x: -width / 2
                    y: -(gauge.radius - 13)
                    antialiasing: true
                    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                   Kirigami.Theme.textColor.b, parent.major ? 0.38 : 0.16)
                }
            }
        }

        // Glowing tip marker + short pointer on the active arc
        Rectangle {
            visible: pg.gaugeFraction > 0.002
            width: 24
            height: width
            radius: width / 2
            x: gauge.cx + Math.cos(gauge.angleRad) * gauge.radius - width / 2
            y: gauge.cy + Math.sin(gauge.angleRad) * gauge.radius - height / 2
            antialiasing: true
            color: pg.qs.accent
            opacity: 0.22
        }
        Rectangle {
            visible: pg.gaugeFraction > 0.002
            width: 11
            height: width
            radius: width / 2
            x: gauge.cx + Math.cos(gauge.angleRad) * gauge.radius - width / 2
            y: gauge.cy + Math.sin(gauge.angleRad) * gauge.radius - height / 2
            antialiasing: true
            color: pg.qs.accent
        }
        Item {
            visible: pg.gaugeFraction > 0.002
            x: gauge.cx
            y: gauge.cy
            width: 0
            height: 0
            rotation: gauge.angle + 90
            Rectangle {
                width: 3
                height: 16
                radius: 1.5
                x: -width / 2
                y: -(gauge.radius - 14)
                antialiasing: true
                color: pg.qs.accent
            }
        }

        // Breathing dot at the start of the scale while latency is measured
        Rectangle {
            visible: pg.running && pg.gaugeFraction <= 0.002
            width: 8
            height: width
            radius: width / 2
            x: gauge.cx + Math.cos(gauge.startAngle * Math.PI / 180) * gauge.radius - width / 2
            y: gauge.cy + Math.sin(gauge.startAngle * Math.PI / 180) * gauge.radius - height / 2
            antialiasing: true
            color: pg.qs.accent
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: parent.visible
                NumberAnimation { from: 0.35; to: 1; duration: 550; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
            }
        }

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -parent.height * 0.07
            spacing: 0
            PC3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: pg.centerValue
                font.pixelSize: Math.min(46, Math.max(28, pg.width * 0.13))
                font.weight: Font.DemiBold
                color: Kirigami.Theme.textColor
            }
            PC3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: pg.centerUnit
                opacity: 0.6
                font: Kirigami.Theme.smallFont
            }
        }

        // Location sits in the open gap between the two arc ends.
        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            y: gauge.cy + Math.sin(gauge.startAngle * Math.PI / 180) * gauge.radius - height / 2
            spacing: 4
            Kirigami.Icon {
                source: "globe"
                Layout.preferredWidth: 12
                Layout.preferredHeight: 12
                isMask: true
                color: pg.qs.accent
                opacity: 0.8
            }
            PC3.Label {
                text: pg.locationLabel
                font: Kirigami.Theme.smallFont
                opacity: 0.65
            }
        }
        }
        }

        // ---- Finished overview
        Item {
            id: overviewWrap
            anchors.fill: parent
            visible: opacity > 0.01
            opacity: pg.done ? 1 : 0
            scale: pg.done ? 1 : 0.94
            transformOrigin: Item.Center
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            Rectangle {
                id: overviewCard
                anchors.fill: parent
                radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
                antialiasing: true
                color: Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.055)
                border.width: 1
                border.color: Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.2)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.largeSpacing * 1.25
                    spacing: Kirigami.Units.smallSpacing

                    // Download
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Kirigami.Units.largeSpacing

                        Rectangle {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            Layout.alignment: Qt.AlignVCenter
                            radius: width / 2
                            antialiasing: true
                            color: Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.16)
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                source: "arrow-down"
                                width: 23
                                height: width
                                isMask: true
                                color: pg.qs.accent
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0
                            PC3.Label {
                                text: i18n("Download")
                                opacity: 0.65
                                font: Kirigami.Theme.smallFont
                            }
                            RowLayout {
                                spacing: 6
                                PC3.Label {
                                    text: pg.bigValue(pg.downMbps)
                                    color: pg.qs.accent
                                    font.pixelSize: Math.min(54, Math.max(36, overviewCard.height * 0.14))
                                    font.weight: Font.DemiBold
                                }
                                PC3.Label {
                                    text: "Mbps"
                                    opacity: 0.55
                                    font: Kirigami.Theme.smallFont
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: 8
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Kirigami.Theme.textColor
                        opacity: 0.1
                    }

                    // Upload
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Kirigami.Units.largeSpacing

                        Rectangle {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            Layout.alignment: Qt.AlignVCenter
                            radius: width / 2
                            antialiasing: true
                            color: Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.16)
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                source: "arrow-up"
                                width: 23
                                height: width
                                isMask: true
                                color: pg.qs.accent
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0
                            PC3.Label {
                                text: i18n("Upload")
                                opacity: 0.65
                                font: Kirigami.Theme.smallFont
                            }
                            RowLayout {
                                spacing: 6
                                PC3.Label {
                                    text: pg.bigValue(pg.upMbps)
                                    color: Kirigami.Theme.textColor
                                    font.pixelSize: Math.min(54, Math.max(36, overviewCard.height * 0.14))
                                    font.weight: Font.DemiBold
                                }
                                PC3.Label {
                                    text: "Mbps"
                                    opacity: 0.55
                                    font: Kirigami.Theme.smallFont
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: 8
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.largeSpacing

                        RowLayout {
                            spacing: 5
                            Rectangle {
                                width: 7
                                height: 7
                                radius: 3.5
                                color: pg.qs.accent
                            }
                            PC3.Label {
                                text: i18n("Ping %1", pg.fmt(pg.pingMs, "ms", 0))
                                font: Kirigami.Theme.smallFont
                                opacity: 0.8
                            }
                        }

                        RowLayout {
                            spacing: 4
                            Kirigami.Icon {
                                source: "globe"
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                isMask: true
                                color: pg.qs.accent
                                opacity: 0.75
                            }
                            PC3.Label {
                                text: pg.locationLabel
                                font: Kirigami.Theme.smallFont
                                opacity: 0.6
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Result cards
    component StatCard: Rectangle {
        id: card
        property string label
        property string value
        property bool active: false
        Layout.fillWidth: true
        Layout.preferredHeight: 52
        radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
        antialiasing: true
        color: active ? Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.14) : pg.qs.tileBg
        border.width: 1
        border.color: active ? pg.qs.accent : pg.qs.tileBorder
        opacity: value === "—" ? 0.78 : 1
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        scale: active ? 1.02 : 1
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0
            PC3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: card.label
                opacity: 0.65
                font: Kirigami.Theme.smallFont
            }
            PC3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: card.value
                font.weight: Font.DemiBold
                color: card.value === "—" ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.textColor
                Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !pg.done
        spacing: Kirigami.Units.smallSpacing
        StatCard {
            label: i18n("Ping")
            value: pg.fmt(pg.pingMs, "ms", 0)
            active: pg.phase === "latency"
        }
        StatCard {
            label: i18n("Download")
            value: pg.fmt(pg.downMbps, "Mbps", 0)
            active: pg.phase === "download"
        }
        StatCard {
            label: i18n("Upload")
            value: pg.fmt(pg.upMbps, "Mbps", 0)
            active: pg.phase === "upload"
        }
    }

    // ---- Big start button with pulsing glow
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 58
        Layout.topMargin: Kirigami.Units.smallSpacing

        Rectangle {
            id: btnGlow
            anchors.fill: startBtn
            radius: startBtn.radius
            antialiasing: true
            color: pg.qs.accent
            opacity: 0
        }
        SequentialAnimation {
            id: glowPulse
            loops: Animation.Infinite
            running: !pg.running
            ParallelAnimation {
                NumberAnimation { target: btnGlow; property: "scale"; from: 1; to: 1.06; duration: 1100; easing.type: Easing.OutQuad }
                NumberAnimation { target: btnGlow; property: "opacity"; from: 0.32; to: 0; duration: 1100; easing.type: Easing.OutQuad }
            }
        }
        Connections {
            target: pg
            function onRunningChanged() {
                if (pg.running) {
                    btnGlow.opacity = 0;
                    btnGlow.scale = 1;
                }
            }
        }

        Rectangle {
            id: startBtn
            anchors.fill: parent
            radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.lighter(pg.qs.accent, 1.16) }
                GradientStop { position: 1.0; color: Qt.darker(pg.qs.accent, 1.08) }
            }
            opacity: pg.running ? 0.82 : 1
            scale: btnArea.pressed ? 0.96 : btnArea.containsMouse && !pg.running ? 1.025 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

            RowLayout {
                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing
                PC3.BusyIndicator {
                    visible: pg.running
                    running: visible
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                }
                Kirigami.Icon {
                    visible: !pg.running
                    source: pg.done ? "view-refresh" : "media-playback-start"
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    isMask: true
                    color: pg.qs.onAccent
                }
                PC3.Label {
                    text: pg.running ? i18n("Testing…") : pg.done ? i18n("Test again") : i18n("Start speedtest")
                    color: pg.qs.onAccent
                    font.weight: Font.DemiBold
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                }
            }

            MouseArea {
                id: btnArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: pg.running ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: pg.startTest()
            }
        }
    }

    PC3.Label {
        Layout.fillWidth: true
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        text: pg.statusText
        color: Kirigami.Theme.negativeTextColor
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
    }

}
