// Aethon
// Copyright (C) 2026 Gonzalo Abbate
//
// Licensed under Creative Commons
// Attribution-NonCommercial-ShareAlike 4.0 International.
//
// https://creativecommons.org/licenses/by-nc-sa/4.0/
import QtQuick 2.15
import "../App"
import "../Layout"
import "../Components"

FocusScope {
    id: root
    anchors.fill: parent
    visible: root.opened || root._closing
    z: 100

    signal closed()

    readonly property var colors: SettingsManager.getCurrentColors()

    property bool opened: false
    property bool _closing: false
    property var currentGame: null
    property int currentIndex: 0
    property var _items: []
    readonly property bool compact: root.height < 340
    readonly property real pad: root.compact ? Math.max(4, Math.round(root.height * 0.025)) : PocketMetrics.spacing
    readonly property real rowH: Math.round(PocketMetrics.bodySize * (root.compact ? 2.0 : 2.4))
    readonly property real rowGap: 2
    readonly property real hintGap: Math.round(PocketMetrics.margin * 0.5)
    readonly property real topSafe: root.compact ? root.pad : PocketMetrics.margin
    readonly property real bottomSafe: hintBar.implicitHeight + root.hintGap * 2
    readonly property real availH: Math.max(0, root.height - root.topSafe - root.bottomSafe)
    readonly property int itemCount: root._items.length
    readonly property real contentH: root.itemCount > 0
        ? root.itemCount * root.rowH + (root.itemCount - 1) * root.rowGap
        : emptyText.implicitHeight
    readonly property real listH: Math.max(root.rowH, Math.min(root.contentH, root.availH - headerCol.implicitHeight - root.pad * 3))
    readonly property real scrollBarWidth: 6
    readonly property real scrollBarMargin: 6

    opacity: root.opened ? 1.0 : 0.0
    Behavior on opacity {
        enabled: EffectsManager.animationsEnabled
        NumberAnimation { duration: EffectsManager.dur(150); easing.type: Easing.OutQuad }
    }

    component ScrollIndicator: Item {
        id: scrollRoot

        property var listView: null
        property int visibleRows: 1
        property real scrollFraction: 0
        property int totalCount: 0
        property color trackColor: "gray"
        property color thumbColor: "white"
        property real barWidth: 6
        property real thumbMinHeight: 16
        property real thumbMaxRatio: 0.3

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: barWidth

        visible: listView !== null && listView.visible && totalCount > visibleRows

        Rectangle {
            id: scrollTrack
            anchors.fill: parent
            radius: width / 2
            color: scrollRoot.trackColor
            opacity: 0.4

            Rectangle {
                id: scrollThumb
                width: parent.width
                radius: width / 2
                color: scrollRoot.thumbColor
                opacity: 0.75
                height: Math.max(scrollRoot.thumbMinHeight,
                                 Math.min(scrollTrack.height * scrollRoot.thumbMaxRatio,
                                          scrollTrack.height * Math.min(1, scrollRoot.visibleRows / Math.max(scrollRoot.totalCount, 1))))
                y: (scrollTrack.height - height) * scrollRoot.scrollFraction

                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
            }
        }
    }

    function open(game) {
        root._closing = false;
        root.currentGame = game;
        root.currentIndex = 0;
        root._refreshItems();
        root.opened = true;
        root.forceActiveFocus();
    }

    function close() {
        if (!root.opened) return;
        root.opened = false;
        root._closing = true;
        root.currentGame = null;
        root.focus = false;
        if (root.parent) root.parent.forceActiveFocus();
        root.closed();
        closeTimer.restart();
    }

    Timer {
        id: closeTimer
        interval: 250
        repeat: false
        onTriggered: root._closing = false;
    }

    function _refreshItems() {
        var arr = [];
        var ls = UserLists.visibleLists;
        for (var i = 0; i < ls.length; i++) {
            arr.push({
                id: ls[i].id,
                name: ls[i].name,
                builtin: ls[i].builtin === true
            });
        }
        root._items = arr;
    }

    function _move(delta) {
        var n = root._items.length;
        if (n === 0) return;
        root.currentIndex = (root.currentIndex + delta + n) % n;
        SoundEngine.scroll();
    }

    function _toggle() {
        if (root._items.length === 0 || !root.currentGame) return;
        var item = root._items[root.currentIndex];
        var was = UserLists.isInList(item.id, root.currentGame);
        UserLists.toggle(item.id, root.currentGame);
        if (was) SoundEngine.back(); else SoundEngine.select();
    }

    Connections {
        target: UserLists
        function onListsChanged() { root._refreshItems(); }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.topSafe + Math.round((root.availH - panel.height) / 2)
        width: Math.min(parent.width - PocketMetrics.margin * 2, 620)
        height: headerCol.implicitHeight + root.listH + root.pad * 3
        color: root.colors.card
        border.color: root.colors.border
        border.width: 1
        radius: EffectsManager.r(8)

        Column {
            id: headerCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.pad
            anchors.leftMargin: root.pad
            anchors.rightMargin: root.pad
            spacing: root.compact ? 2 : 4

            Text {
                width: parent.width
                text: Language.t("lists_picker_title")
                color: root.colors.fg
                font.pixelSize: PocketMetrics.bodySize * (root.compact ? 1.05 : 1.15)
                font.bold: true
                font.family: SettingsManager.fontFamily
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: root.currentGame ? GameUtils.cleanGameTitle(root.currentGame.title) : ""
                color: root.colors.muted
                font.pixelSize: PocketMetrics.bodySize * (root.compact ? 0.75 : 0.85)
                font.family: SettingsManager.fontFamily
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            Rectangle {
                width: parent.width
                height: 1
                color: root.colors.border
            }
        }

        Item {
            id: listBox
            anchors.top: headerCol.bottom
            anchors.topMargin: root.pad
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.pad
            anchors.rightMargin: root.pad
            height: root.listH

            ListView {
                id: listView
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width - (scrollInd.visible ? root.scrollBarWidth + root.scrollBarMargin : 0)
                clip: true
                interactive: false
                spacing: root.rowGap
                model: root._items
                currentIndex: root.currentIndex
                highlightMoveDuration: 120
                visible: root.itemCount > 0

                readonly property int visibleRows: Math.max(1, Math.floor(height / (root.rowH + root.rowGap)))
                readonly property real scrollFraction: count > visibleRows ? currentIndex / Math.max(1, count - 1) : 0

                delegate: Item {
                    id: rowItem
                    readonly property bool selected: index === root.currentIndex
                    readonly property bool inList: root.currentGame ? UserLists.isInList(modelData.id, root.currentGame) : false
                    width: listView.width
                    height: root.rowH

                    Rectangle {
                        anchors.fill: parent
                        radius: EffectsManager.r(6)
                        color: root.colors.accent
                        opacity: rowItem.selected ? 0.16 : 0
                        Behavior on opacity {
                            enabled: EffectsManager.animationsEnabled
                            NumberAnimation { duration: 120 }
                        }
                    }

                    Rectangle {
                        width: 4
                        radius: EffectsManager.r(2)
                        color: root.colors.accent
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: root.compact ? 4 : 6
                        opacity: rowItem.selected ? 1.0 : 0.0
                        Behavior on opacity {
                            enabled: EffectsManager.animationsEnabled
                            NumberAnimation { duration: 120 }
                        }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: root.compact ? 14 : 18
                        anchors.rightMargin: 12
                        spacing: root.compact ? 8 : 10

                        Rectangle {
                            id: dot
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(PocketMetrics.bodySize * (root.compact ? 0.95 : 1.1))
                            height: width
                            radius: width / 2
                            border.width: 1
                            border.color: rowItem.inList ? root.colors.accent : root.colors.muted
                            color: rowItem.inList ? root.colors.accent : "transparent"

                            Behavior on color {
                                enabled: EffectsManager.animationsEnabled
                                ColorAnimation { duration: EffectsManager.dur(120) }
                            }
                            Behavior on border.color {
                                enabled: EffectsManager.animationsEnabled
                                ColorAnimation { duration: EffectsManager.dur(120) }
                            }
                        }

                        MarqueeText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - dot.width - parent.spacing
                            text: modelData.name
                            color: rowItem.selected ? root.colors.accent : root.colors.fg
                            pixelSize: PocketMetrics.bodySize * (root.compact ? 0.95 : 1.05)
                            bold: rowItem.selected
                            active: rowItem.selected && root.opened
                            padVertical: 0
                        }
                    }
                }
            }

            ScrollIndicator {
                id: scrollInd
                listView: listView
                visibleRows: listView.visibleRows
                scrollFraction: listView.scrollFraction
                totalCount: listView.count
                trackColor: root.colors.bg
                thumbColor: root.colors.accent
                barWidth: root.scrollBarWidth
            }

            Text {
                id: emptyText
                visible: root.itemCount === 0
                width: parent.width
                text: Language.t("lists_picker_empty")
                color: root.colors.muted
                font.pixelSize: PocketMetrics.bodySize * 0.9
                font.family: SettingsManager.fontFamily
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }

    HintBar {
        id: hintBar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.hintGap
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: PocketMetrics.margin
        anchors.rightMargin: PocketMetrics.margin
        text: Language.t("lists_picker_hint")
        textSize: PocketMetrics.bodySize * 0.8
        color: root.colors.muted
        contentOpacity: 1.0
    }

    Keys.onPressed: {
        if (!root.opened) return;

        if (event.key === Qt.Key_Up) {
            event.accepted = true; root._move(-1); return;
        }
        if (event.key === Qt.Key_Down) {
            event.accepted = true; root._move(1); return;
        }
        if (api.keys.isAccept(event) && !event.isAutoRepeat) {
            event.accepted = true; root._toggle(); return;
        }
        if (api.keys.isCancel(event) && !event.isAutoRepeat) {
            event.accepted = true; SoundEngine.back(); root.close(); return;
        }
    }
}
