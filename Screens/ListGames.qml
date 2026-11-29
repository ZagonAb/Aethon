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
    focus: true

    readonly property string listId: AppState.currentUserListId
    readonly property var listRef: UserLists.getList(root.listId)

    readonly property var gamesList: {
        if (!root.listRef) return [];
        var all = UserLists.resolvedGames(root.listId);
        var out = [];
        for (var i = 0; i < all.length; i++)
            if (!all[i].orphan) out.push(all[i]);
            return out;
    }
    readonly property int count: root.gamesList.length

    property int currentIndex: 0
    readonly property var currentGameRef: (root.currentIndex >= 0 && root.currentIndex < root.count)
    ? root.gamesList[root.currentIndex].game : null

    SettleGate {
        id: settleGate
        input: root.currentGameRef
    }
    readonly property var shownGameRef: settleGate.output
    readonly property bool scrolling: settleGate.settling
    readonly property string artSource: GameUtils.getPreferredArt(root.shownGameRef, "gameLists")
    readonly property var colors: SettingsManager.getCurrentColors()

    property string _armedRemoveId: ""
    property int lastStepDirection: 0

    Component.onCompleted: {
        if (AppState.currentGame && AppState.currentGameIndex >= 0 && root.count > 0) {
            var currentId = UserLists.gameId(AppState.currentGame);
            var found = -1;
            for (var i = 0; i < root.count; i++) {
                if (UserLists.gameId(root.gamesList[i].game) === currentId) { found = i; break; }
            }
            if (found >= 0) root.commitIndex(found);
            else root.commitIndex(0);
        } else if (root.count > 0) {
            root.commitIndex(0);
        }
        settleGate.snap();
    }

    onCountChanged: {
        if (root.currentIndex >= root.count)
            root.currentIndex = Math.max(0, root.count - 1);
    }

    Connections {
        target: UserLists
        function onListRemoved(removedId) {
            if (removedId === root.listId) NavigationManager.goBack();
        }
    }

    function commitIndex(index) {
        root.currentIndex = index;
        if (index >= 0 && index < root.count) {
            AppState.selectGame(root.gamesList[index].game, index);
        }
    }

    function stepGame(direction) {
        if (root.count < 2) return;
        root.lastStepDirection = direction;
        root.commitIndex((root.currentIndex + direction + root.count) % root.count);
    }

    function _handleRemove() {
        if (!root.currentGameRef) return;
        var gid = UserLists.gameId(root.currentGameRef);
        if (root._armedRemoveId === gid) {
            UserLists.removeGame(root.listId, root.currentGameRef);
            root._armedRemoveId = "";
            SoundEngine.back();
            if (root.count > 0 && root.currentIndex >= root.count) {
                root.commitIndex(root.count - 1);
            }
        } else {
            root._armedRemoveId = gid;
            SoundEngine.select();
        }
    }

    NumberAnimation {
        id: pulseSlide
        target: contentSlide
        property: "x"
        from: root.lastStepDirection > 0 ? PocketMetrics.animationDistance
        : root.lastStepDirection < 0 ? -PocketMetrics.animationDistance : 0
        to: 0
        duration: EffectsManager.dur(180)
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: pulseAnim
        target: contentColumn
        property: "opacity"
        from: 0.35
        to: 1.0
        duration: EffectsManager.dur(150)
        easing.type: Easing.OutQuad
        onStarted: pulseSlide.restart()
    }
    onCurrentIndexChanged: pulseAnim.restart()

    Rectangle { anchors.fill: parent; color: root.colors.bg; opacity: EffectsManager.particlesEnabled ? 0.5 : 1.0 }

    Item {
        id: headerArea
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: PocketMetrics.headerHeight

        Text {
            anchors.left: parent.left
            anchors.leftMargin: PocketMetrics.margin
            anchors.verticalCenter: parent.verticalCenter
            text: root.listRef ? root.listRef.name : Language.t("lists_title")
            color: root.colors.muted
            font.pixelSize: PocketMetrics.titleSize * 0.85
            font.bold: true
            font.family: SettingsManager.fontFamily
        }
    }

    Column {
        id: contentColumn
        anchors.centerIn: parent
        spacing: PocketMetrics.spacing
        visible: root.count > 0

        transform: Translate { id: contentSlide; x: 0 }

        GameArtCard {
            width: PocketMetrics.cardWidth
            height: PocketMetrics.cardHeight
            anchors.horizontalCenter: parent.horizontalCenter
            game: root.currentGameRef
            artSource: root.artSource
            colors: root.colors
        }

        GameTitle {
            width: Math.min(root.width - PocketMetrics.margin * 2, 900)
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentGameRef ? GameUtils.cleanGameTitle(root.currentGameRef.title) : ""
            favorite: root.currentGameRef ? root.currentGameRef.favorite === true : false
            showFavorite: true
            colors: root.colors
        }

        Text {
            text: root.shownGameRef ? GameUtils.gameMetadataLine(root.shownGameRef, true) : "\u00A0"
            color: root.colors.fg
            font.pixelSize: PocketMetrics.bodySize
            font.family: SettingsManager.fontFamily
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - PocketMetrics.margin * 2, 900)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            text: root.count > 0 ? ((root.currentIndex + 1) + " / " + root.count) : ""
            color: root.colors.muted
            font.pixelSize: PocketMetrics.bodySize
            font.family: SettingsManager.fontFamily
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.count === 0
        text: Language.t("lists_empty")
        color: root.colors.muted
        font.pixelSize: PocketMetrics.bodySize
        font.family: SettingsManager.fontFamily
    }

    HintBar {
        id: hintBar
        visible: root._armedRemoveId === ""
        anchors.bottom: parent.bottom
        anchors.bottomMargin: PocketMetrics.margin * 0.5
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: PocketMetrics.margin
        anchors.rightMargin: PocketMetrics.margin
        text: Language.t("lists_list_games_hint")
        textSize: PocketMetrics.bodySize * 0.8
        color: root.colors.muted
        contentOpacity: 1.0
    }

    InlineGlyphText {
        visible: root._armedRemoveId !== ""
        anchors.bottom: parent.bottom
        anchors.bottomMargin: PocketMetrics.margin * 0.5
        anchors.horizontalCenter: parent.horizontalCenter
        maxWidth: root.width - PocketMetrics.margin * 2
        text: Language.t("lists_remove_confirm")
        textSize: PocketMetrics.bodySize * 0.8
        color: "#ff6b6b"
    }

    Keys.onLeftPressed: {
        SoundEngine.scroll();
        root._armedRemoveId = "";
        root.stepGame(-1);
    }
    Keys.onRightPressed: {
        SoundEngine.scroll();
        root._armedRemoveId = "";
        root.stepGame(1);
    }
    Keys.onPressed: {
        if (api.keys.isAccept(event) && !event.isAutoRepeat) {
            event.accepted = true;
            if (root.currentGameRef) NavigationManager.enterGameDetails();
            return;
        }
        if (api.keys.isFilters(event) && !event.isAutoRepeat) {
            event.accepted = true;
            root._handleRemove();
            return;
        }
        if (api.keys.isCancel(event) && !event.isAutoRepeat) {
            event.accepted = true;
            NavigationManager.goBack();
        }
    }
}
