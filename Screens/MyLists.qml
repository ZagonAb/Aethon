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

    readonly property var colors: SettingsManager.getCurrentColors()
    readonly property bool vkEnabled: SettingsManager.showVirtualKeyboard

    property int currentIndex: 0
    property bool _initialized: false
    property bool showNewDialog: false
    property string nameError: ""
    property string dialogZone: "input"
    readonly property bool vkShown: root.showNewDialog && root.vkEnabled
    readonly property bool compact: root.height < 340
    readonly property real dlgPad: root.compact ? Math.max(4, Math.round(root.height * 0.025)) : PocketMetrics.spacing
    readonly property real dlgRowH: PocketMetrics.bodySize * (root.compact ? 2.0 : 2.6)
    readonly property real dlgVkGap: root.compact ? 2 : PocketMetrics.spacing
    readonly property real dlgBtnH: PocketMetrics.bodySize * (root.compact ? 2.0 : 2.4)
    readonly property real dlgTopSafe: Math.round(Math.min(PocketMetrics.headerHeight, root.height * 0.10))
    + Math.max(2, Math.round(PocketMetrics.margin * 0.25))
    readonly property real dlgVkTop: root.height - root.dlgVkGap - newVk.totalHeight
    readonly property bool vkActive: root.vkShown && root.dialogZone === "keyboard"

    readonly property var items: {
        var arr = UserLists.visibleLists.slice();
        arr.push({ id: "__new__", name: Language.t("lists_new_label"), builtin: false, isNew: true });
        return arr;
    }

    readonly property var currentItem: (root.currentIndex >= 0 && root.currentIndex < root.items.length)
    ? root.items[root.currentIndex] : null

    readonly property string hintText: {
        var it = root.currentItem;
        if (!it) return "";
        if (it.isNew) return Language.t("lists_hint_new");
        if (it.builtin === true) return Language.t("lists_hint_builtin");
        return Language.t("lists_hint");
    }

    Component.onCompleted: {
        root._restoreSelection();
        if (root.currentIndex >= root.items.length) root.currentIndex = 0;
        root._initialized = true;
        root.forceActiveFocus();
        root._syncView(true);
        Qt.callLater(function() { root._syncView(true); });
    }

    onItemsChanged: {
        if (root.currentIndex >= root.items.length)
            root.currentIndex = Math.max(0, root.items.length - 1);
        root._rememberSelection();
        Qt.callLater(function() { root._syncView(true); });
    }

    onCurrentIndexChanged: {
        root._rememberSelection();
        root._syncView(false);
    }

    function _rememberSelection() {
        if (!root._initialized) return;
        var it = root.currentItem;
        AppState.myListsSelectedId = (it && it.isNew !== true) ? it.id : "";
    }

    function _restoreSelection() {
        var id = AppState.myListsSelectedId;
        if (!id) return;
        for (var i = 0; i < root.items.length; i++) {
            if (root.items[i].id === id) {
                root.currentIndex = i;
                return;
            }
        }
    }

    Connections {
        target: UserLists
        function onListRemoved(removedId) {
            var n = UserLists.visibleLists.length;
            root.currentIndex = n > 0 ? Math.max(0, Math.min(root.currentIndex, n - 1)) : 0;
            Qt.callLater(function() { root._syncView(true); });
        }
    }

    function _syncView(instant) {
        var n = selectorList.count;
        if (n <= 0) return;
        var idx = Math.max(0, Math.min(root.currentIndex, n - 1));
        selectorList.forceLayout();
        selectorList.currentIndex = idx;
        if (instant) selectorList.positionViewAtIndex(idx, ListView.Center);
    }

    function _selectById(id) {
        for (var i = 0; i < root.items.length; i++) {
            if (root.items[i].id === id) {
                root.currentIndex = i;
                break;
            }
        }
        Qt.callLater(function() { root._syncView(false); });
    }

    function _move(delta) {
        if (root.items.length === 0) return;
        var next = Math.max(0, Math.min(root.items.length - 1, root.currentIndex + delta));
        if (next === root.currentIndex) return;
        root.currentIndex = next;
        SoundEngine.scroll();
    }

    function _activate() {
        var it = root.currentItem;
        if (!it) return;
        if (it.isNew) { root._openNewDialog(); return; }
        SoundEngine.select();
        AppState.myListsSelectedId = it.id;
        NavigationManager.enterListGames(it.id);
    }

    function _manage() {
        var it = root.currentItem;
        if (!it) return;
        if (it.isNew) { root._openNewDialog(); return; }
        if (it.builtin === true) { SoundEngine.back(); return; }
        SoundEngine.select();
        listMenu.open(it.id, it.name);
    }

    function _focusKeyboard() {
        root.dialogZone = "keyboard";
        Qt.callLater(function() { if (root.showNewDialog) newVk.forceActiveFocus(); });
    }

    function _focusInput() {
        root.dialogZone = "input";
        Qt.callLater(function() { if (root.showNewDialog) newNameInput.forceActiveFocus(); });
    }

    function _openNewDialog() {
        SoundEngine.select();
        root.nameError = "";
        newNameInput.text = "";
        root.showNewDialog = true;

        if (root.vkEnabled) root._focusKeyboard();
        else root._focusInput();
    }

    function _restoreFocus() {
        newVk.focus = false;
        newNameInput.focus = false;
        newDialog.focus = false;
        root.forceActiveFocus();
    }

    function _closeNewDialog() {
        root.showNewDialog = false;
        root.dialogZone = "input";
        root.nameError = "";
        newNameInput.text = "";
        root._restoreFocus();
        Qt.callLater(function() { root._restoreFocus(); });
    }

    function _saveNewDialog() {
        var clean = UserLists.cleanName(newNameInput.text);
        var err = UserLists.validateName(clean, "");
        if (err !== "") {
            if (err === "duplicate") root.nameError = Language.t("lists_name_exists");
            else if (err === "limit") root.nameError = Language.t("lists_limit_reached");
            SoundEngine.back();
            return;
        }
        var newId = UserLists.addList(clean);
        if (!newId) { SoundEngine.back(); return; }
        SoundEngine.select();
        root._selectById(newId);
        root._closeNewDialog();
    }

    Rectangle { anchors.fill: parent; color: root.colors.bg; opacity: EffectsManager.particlesEnabled ? 0.5 : 1.0 }

    ListView {
        id: selectorList
        anchors.centerIn: parent
        width: parent.width - PocketMetrics.margin * 2
        height: PocketMetrics.titleSize * 1.6
        visible: !root.showNewDialog
        orientation: ListView.Horizontal
        spacing: PocketMetrics.spacing * 2
        clip: true
        interactive: false

        model: root.items
        highlightRangeMode: ListView.StrictlyEnforceRange

        preferredHighlightBegin: selectorList.currentItem
        ? (selectorList.width - selectorList.currentItem.width) / 2
        : selectorList.width / 2
        preferredHighlightEnd: selectorList.currentItem
        ? (selectorList.width + selectorList.currentItem.width) / 2
        : selectorList.width / 2

        highlightMoveDuration: EffectsManager.dur(200)

        delegate: Item {
            readonly property bool selected: index === root.currentIndex

            width: Math.min(measure.implicitWidth, selectorList.width * 0.7)
            height: selectorList.height

            Text {
                id: measure
                visible: false
                text: modelData.name
                font.pixelSize: PocketMetrics.titleSize
                font.bold: parent.selected
                font.family: SettingsManager.fontFamily
            }

            Text {
                id: label
                anchors.centerIn: parent
                width: parent.width
                text: modelData.name
                elide: Text.ElideRight
                color: parent.selected ? root.colors.accent : root.colors.muted
                font.pixelSize: PocketMetrics.titleSize
                font.bold: parent.selected
                font.family: SettingsManager.fontFamily
                scale: parent.selected ? 1.08 : 1.0
                transformOrigin: Item.Center

                Behavior on color {
                    enabled: EffectsManager.animationsEnabled
                    ColorAnimation { duration: EffectsManager.dur(140) }
                }
                Behavior on scale {
                    enabled: EffectsManager.animationsEnabled
                    NumberAnimation { duration: EffectsManager.dur(140); easing.type: Easing.OutQuad }
                }
            }
        }
    }

    Text {
        anchors.top: selectorList.bottom
        anchors.topMargin: PocketMetrics.spacing * 0.5
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !root.showNewDialog && root.currentItem !== null && root.currentItem.isNew !== true
        text: root.currentItem ? (UserLists.countInList(root.currentItem.id) + " " + Language.t("label_games")) : ""
        color: root.colors.muted
        font.pixelSize: PocketMetrics.bodySize * 0.9
        font.family: SettingsManager.fontFamily
    }

    HintBar {
        id: hintBar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: PocketMetrics.margin * 0.5
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: PocketMetrics.margin
        anchors.rightMargin: PocketMetrics.margin
        visible: !root.showNewDialog
        text: root.hintText
        textSize: PocketMetrics.bodySize * 0.8
        color: root.colors.muted
        contentOpacity: 1.0
    }

    FocusScope {
        id: newDialog

        anchors.fill: parent
        visible: root.showNewDialog || opacity > 0.01
        z: 50
        opacity: root.showNewDialog ? 1.0 : 0.0

        Behavior on opacity {
            enabled: EffectsManager.animationsEnabled
            NumberAnimation { duration: EffectsManager.dur(150); easing.type: Easing.OutQuad }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.65)
            MouseArea {
                anchors.fill: parent
                onClicked: { if (!root.vkShown) root._closeNewDialog(); }
            }
        }

        Rectangle {
            id: newPanel
            anchors.horizontalCenter: parent.horizontalCenter

            y: {
                var centered = Math.round((root.height - newPanel.height) / 2)
                - (root.vkShown ? Math.round(root.height * 0.2) : 0);
                var maxY = (root.vkShown ? root.dlgVkTop - (root.compact ? 2 : 4) : root.height) - newPanel.height;
                return Math.max(root.dlgTopSafe, Math.min(centered, maxY));
            }
            width: Math.min(parent.width - PocketMetrics.margin * 2, 560)
            height: newCol.implicitHeight + root.dlgPad * 2
            color: root.colors.card
            border.color: root.colors.border
            border.width: 1
            radius: EffectsManager.r(8)

            Column {
                id: newCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: root.dlgPad
                anchors.leftMargin: root.dlgPad
                anchors.rightMargin: root.dlgPad
                spacing: root.dlgPad * 0.8

                Text {
                    width: parent.width
                    text: Language.t("lists_new_title")
                    color: root.colors.fg
                    font.pixelSize: PocketMetrics.bodySize * 1.15
                    font.bold: true
                    font.family: SettingsManager.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: parent.width
                    height: root.dlgRowH
                    color: root.colors.bg
                    border.color: (newNameInput.activeFocus || root.vkActive) ? root.colors.accent : root.colors.border
                    border.width: 1
                    radius: EffectsManager.r(4)

                    TextInput {
                        id: newNameInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.colors.fg
                        font.pixelSize: PocketMetrics.bodySize * 1.1
                        font.family: SettingsManager.fontFamily
                        selectByMouse: true
                        clip: true
                        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

                        onTextChanged: root.nameError = ""

                        cursorDelegate: Rectangle {
                            width: Math.max(2, Math.round(newNameInput.font.pixelSize * 0.55))
                            height: newNameInput.cursorRectangle.height
                            color: root.colors.accent
                            opacity: 0.7
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: Language.t("lists_name_placeholder")
                            color: root.colors.muted
                            font.pixelSize: parent.font.pixelSize
                            font.family: parent.font.family
                            visible: newNameInput.text === ""
                        }

                        Keys.onPressed: {
                            if (root.vkActive) return;

                            if (event.text && event.text.length > 0 && event.text.charCodeAt(0) >= 32) return;

                            if (event.key === Qt.Key_Escape) {
                                event.accepted = true;
                                SoundEngine.back();
                                root._closeNewDialog();
                                return;
                            }

                            if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                                event.accepted = true;
                                SoundEngine.back();
                                root._closeNewDialog();
                                return;
                            }

                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                event.accepted = true;
                                root._saveNewDialog();
                                return;
                            }

                            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                                event.accepted = true;
                                if (root.vkEnabled) {
                                    SoundEngine.select();
                                    root._focusKeyboard();
                                } else {
                                    root._saveNewDialog();
                                }
                                return;
                            }
                        }
                    }

                    Rectangle {
                        id: vkCursor
                        visible: root.vkActive
                        x: newNameInput.x + newNameInput.cursorRectangle.x
                        y: newNameInput.y + newNameInput.cursorRectangle.y
                        width: Math.max(2, Math.round(newNameInput.font.pixelSize * 0.55))
                        height: newNameInput.cursorRectangle.height
                        color: root.colors.accent
                        opacity: 0.7

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: vkCursor.visible && EffectsManager.loopingAnimationsEnabled
                            NumberAnimation { to: 0.15; duration: 450 }
                            NumberAnimation { to: 0.7; duration: 450 }
                        }
                    }
                }

                Text {
                    visible: root.nameError !== ""
                    width: parent.width
                    text: root.nameError
                    color: "#ff6b6b"
                    font.pixelSize: PocketMetrics.bodySize * 0.85
                    font.family: SettingsManager.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
            }
        }

        VirtualKeyboard {
            id: newVk
            anchors.fill: parent
            visible: root.vkShown
            active: root.vkActive
            target: newNameInput
            showSearchButton: true
            showHideButton: false
            bottomGap: root.dlgVkGap
            submitLabel: "OK"
            submitEnabled: newNameInput.text.trim() !== ""

            onSubmitted: root._saveNewDialog()

            onCanceled: {
                SoundEngine.back();
                root._closeNewDialog();
            }
        }

        Keys.onPressed: {
            if (root.vkActive) return;
            if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                event.accepted = true;
                SoundEngine.back();
                root._closeNewDialog();
            }
        }
    }

    ListMenu {
        id: listMenu
    }

    Keys.onLeftPressed: {
        if (root.showNewDialog || listMenu.visible) return;
        root._move(-1);
    }
    Keys.onRightPressed: {
        if (root.showNewDialog || listMenu.visible) return;
        root._move(1);
    }
    Keys.onPressed: {
        if (listMenu.visible) return;
        if (root.showNewDialog) return;

        if (api.keys.isAccept(event) && !event.isAutoRepeat) {
            event.accepted = true;
            root._activate();
        } else if (api.keys.isDetails(event) && !event.isAutoRepeat) {
            event.accepted = true;
            root._manage();
        } else if (api.keys.isFilters(event) && !event.isAutoRepeat) {
            event.accepted = true;
            root._openNewDialog();
        } else if (api.keys.isCancel(event) && !event.isAutoRepeat) {
            event.accepted = true;
            NavigationManager.goBack();
        }
    }
}