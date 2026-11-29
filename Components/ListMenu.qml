// Aethon
// Copyright (C) 2026 Gonzalo Abbate
//
// Licensed under Creative Commons
// Attribution-NonCommercial-ShareAlike 4.0 International.
//
// https://creativecommons.org/licenses/by-nc-sa/4.0/
import QtQuick 2.15
import QtGraphicalEffects 1.15
import "../App"
import "../Layout"
import "../Components"

FocusScope {
    id: root

    anchors.fill: parent

    visible: root.shown || opacity > 0.01
    z: 100

    readonly property var colors: SettingsManager.getCurrentColors()
    readonly property bool vkEnabled: SettingsManager.showVirtualKeyboard
    readonly property bool compact: root.height < 340
    readonly property real dlgPad: root.compact ? Math.max(4, Math.round(root.height * 0.025)) : PocketMetrics.spacing
    readonly property real dlgRowH: PocketMetrics.bodySize * (root.compact ? 2.0 : 2.6)
    readonly property real dlgVkGap: root.compact ? 2 : PocketMetrics.spacing
    readonly property real dlgBtnH: PocketMetrics.bodySize * (root.compact ? 2.0 : 2.4)
    readonly property real dlgTopSafe: Math.round(Math.min(PocketMetrics.headerHeight, root.height * 0.10))
    + Math.max(2, Math.round(PocketMetrics.margin * 0.25))
    readonly property real dlgVkTop: root.height - root.dlgVkGap - vk.totalHeight
    readonly property real dlgVPad: root.dlgPad * (root.compact ? 3 : 4)
    property bool shown: false
    property string listId: ""
    property string listName: ""
    property int currentIndex: 0
    property int deleteIndex: 1
    property string mode: "menu"
    property string nameError: ""
    property string dialogZone: "input"
    property int renameButtonIndex: 0
    readonly property var _renameActions: ["ra_ok", "ra_cancel"]
    readonly property bool buttonsZone: root.mode === "rename" && !root.vkEnabled && root.dialogZone === "buttons"
    readonly property bool vkShown: root.shown && root.mode === "rename" && root.vkEnabled
    readonly property bool vkActive: root.vkShown && root.dialogZone === "keyboard"

    property var _actions: [
        { id: "rename",  label: Language.t("lists_manage_rename") },
        { id: "delete",  label: Language.t("lists_manage_delete") },
        { id: "close",   label: Language.t("lists_manage_close")  }
    ]

    opacity: root.shown ? 1.0 : 0.0

    Behavior on opacity {
        enabled: EffectsManager.animationsEnabled
        NumberAnimation { duration: EffectsManager.dur(150); easing.type: Easing.OutQuad }
    }

    function _focusKeyboard() {
        root.dialogZone = "keyboard";
        Qt.callLater(function() { if (root.shown && root.mode === "rename") vk.forceActiveFocus(); });
    }

    function _focusInput(selectAll) {
        root.dialogZone = "input";
        Qt.callLater(function() {
            if (!root.shown || root.mode !== "rename") return;
            nameInput.forceActiveFocus();
            if (selectAll) nameInput.selectAll();
        });
    }

    function _focusButtons() {
        root.dialogZone = "buttons";
        root.renameButtonIndex = 0;
        root._takeFocus();
        SoundEngine.scroll();
    }

    function _moveRenameButton(delta) {
        var n = Math.max(0, Math.min(root._renameActions.length - 1, root.renameButtonIndex + delta));
        if (n === root.renameButtonIndex) return;
        root.renameButtonIndex = n;
        SoundEngine.scroll();
    }

    function _activateRenameButton() {
        if (root.renameButtonIndex === 0) root._saveRename();
        else root._cancelRename();
    }

    function _backspace() {
        if (nameInput.selectedText.length > 0)
            nameInput.remove(nameInput.selectionStart, nameInput.selectionEnd);
        else if (nameInput.cursorPosition > 0)
            nameInput.remove(nameInput.cursorPosition - 1, nameInput.cursorPosition);
    }

    function _clearInnerFocus() {
        vk.focus = false;
        nameInput.focus = false;
    }

    function _takeFocus() {
        root._clearInnerFocus();
        root.forceActiveFocus();
    }

    function _releaseFocusToParent() {
        root._clearInnerFocus();
        root.focus = false;
        if (root.parent) root.parent.forceActiveFocus();
    }

    function open(id, name) {
        if (UserLists.isBuiltin(id)) return;
        root.listId = id;
        root.nameError = "";
        root.listName = name;
        root.currentIndex = 0;
        root.deleteIndex = 1;
        root.mode = "menu";
        root.dialogZone = "input";
        root.shown = true;
        root._takeFocus();
    }

    function close() {
        root.shown = false;
        root.mode = "menu";
        root.dialogZone = "input";
        root._releaseFocusToParent();
        Qt.callLater(function() {
            if (!root.shown) root._releaseFocusToParent();
        });
    }

    function _backToMenu(index) {
        root.mode = "menu";
        root.dialogZone = "input";
        root.currentIndex = index;
        root._takeFocus();
        Qt.callLater(function() { if (root.shown && root.mode === "menu") root._takeFocus(); });
    }

    function _moveAction(delta) {
        var n = root._actions.length;
        root.currentIndex = (root.currentIndex + delta + n) % n;
        SoundEngine.scroll();
    }

    function _activate() {
        var a = root._actions[root.currentIndex];
        if (!a) return;
        if (a.id === "rename") {
            SoundEngine.select();
            root.nameError = "";
            nameInput.text = root.listName;
            root.renameButtonIndex = 0;
            root.mode = "rename";
            if (root.vkEnabled) root._focusKeyboard();
            else root._focusInput(true);
        } else if (a.id === "delete") {
            SoundEngine.select();
            root.deleteIndex = 1;
            root.mode = "confirm_delete";
        } else {
            SoundEngine.back();
            root.close();
        }
    }

    function _saveRename() {
        var clean = UserLists.cleanName(nameInput.text);
        var err = UserLists.validateName(clean, root.listId);
        if (err !== "") {
            if (err === "duplicate") root.nameError = Language.t("lists_name_exists");
            SoundEngine.back();
            if (!root.vkEnabled) root._focusInput(false);
            return;
        }
        if (UserLists.renameList(root.listId, clean)) {
            root.listName = clean;
            SoundEngine.select();
        }
        root._backToMenu(0);
    }

    function _cancelRename() {
        SoundEngine.back();
        root._backToMenu(0);
    }

    function _moveDelete(delta) {
        var n = root.deleteIndex + delta;
        if (n < 0 || n > 1) return;
        root.deleteIndex = n;
        SoundEngine.scroll();
    }

    function _confirmDelete() {
        SoundEngine.back();
        UserLists.removeList(root.listId);
        root.close();
    }

    function _activateDelete() {
        if (root.deleteIndex === 0) {
            root._confirmDelete();
        } else {
            SoundEngine.back();
            root._backToMenu(1);
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.65)

        MouseArea {
            anchors.fill: parent
            onClicked: { if (!root.vkShown) root.close(); }
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter

        y: {
            var centered = Math.round((root.height - panel.height) / 2)
            - (root.vkShown ? Math.round(root.height * 0.2) : 0);
            var maxY = (root.vkShown ? root.dlgVkTop - (root.compact ? 2 : 4) : root.height) - panel.height;
            return Math.max(root.dlgTopSafe, Math.min(centered, maxY));
        }
        width: Math.min(parent.width - PocketMetrics.margin * 2, 560)
        height: (root.mode === "menu" ? colMenu.implicitHeight
        : root.mode === "rename" ? colRename.implicitHeight
        : colDelete.implicitHeight) + titleText.implicitHeight + root.dlgVPad
        color: root.colors.card
        border.color: root.colors.border
        border.width: 1
        radius: EffectsManager.r(8)

        Text {
            id: titleText
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.dlgPad
            anchors.leftMargin: root.dlgPad
            anchors.rightMargin: root.dlgPad
            text: root.mode === "rename" ? Language.t("lists_rename_title")
            : root.mode === "confirm_delete" ? Language.t("lists_delete_confirm_title")
            : Language.t("lists_manage_title")
            color: root.colors.fg
            font.pixelSize: PocketMetrics.bodySize * 1.1
            font.bold: true
            font.family: SettingsManager.fontFamily
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Column {
            id: colMenu
            visible: root.mode === "menu"
            anchors.top: titleText.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.dlgPad
            anchors.leftMargin: root.dlgPad
            anchors.rightMargin: root.dlgPad
            spacing: 2

            Repeater {
                model: root._actions
                delegate: Item {
                    id: actionRow
                    readonly property bool selected: index === root.currentIndex
                    width: parent.width
                    height: root.dlgRowH

                    Rectangle {
                        anchors.fill: parent
                        radius: EffectsManager.r(6)
                        color: root.colors.accent
                        opacity: actionRow.selected ? 0.16 : 0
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
                        opacity: actionRow.selected ? 1.0 : 0.0
                        Behavior on opacity {
                            enabled: EffectsManager.animationsEnabled
                            NumberAnimation { duration: 120 }
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: root.compact ? 14 : 18
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: actionRow.selected ? root.colors.accent : root.colors.fg
                        font.pixelSize: PocketMetrics.bodySize * 1.05
                        font.bold: true
                        font.family: SettingsManager.fontFamily
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Column {
            id: colRename
            visible: root.mode === "rename"
            anchors.top: titleText.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.dlgPad
            anchors.leftMargin: root.dlgPad
            anchors.rightMargin: root.dlgPad
            spacing: root.dlgPad * 0.8

            Rectangle {
                width: parent.width
                height: root.dlgRowH
                color: root.colors.bg
                border.color: (nameInput.activeFocus || root.vkActive) ? root.colors.accent : root.colors.border
                border.width: 1
                radius: EffectsManager.r(4)

                TextInput {
                    id: nameInput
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
                        width: Math.max(2, Math.round(nameInput.font.pixelSize * 0.55))
                        height: nameInput.cursorRectangle.height
                        color: root.colors.accent
                        opacity: 0.7
                    }

                    Keys.onPressed: {
                        if (root.vkActive) return;

                        if (event.text && event.text.length > 0 && event.text.charCodeAt(0) >= 32) return;

                        if (!root.vkEnabled) {
                            if (event.key === Qt.Key_Backspace) {
                                event.accepted = true;
                                root._backspace();
                                return;
                            }
                            if (event.key === Qt.Key_Down) {
                                event.accepted = true;
                                root._focusButtons();
                                return;
                            }
                        }

                        if (event.key === Qt.Key_Escape) {
                            event.accepted = true;
                            root._cancelRename();
                            return;
                        }

                        if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                            event.accepted = true;
                            root._cancelRename();
                            return;
                        }

                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            event.accepted = true;
                            root._saveRename();
                            return;
                        }

                        if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                            event.accepted = true;
                            if (root.vkEnabled) {
                                SoundEngine.select();
                                root._focusKeyboard();
                            } else {
                                root._saveRename();
                            }
                            return;
                        }
                    }
                }

                Rectangle {
                    id: vkCursor
                    visible: root.vkActive
                    x: nameInput.x + nameInput.cursorRectangle.x
                    y: nameInput.y + nameInput.cursorRectangle.y
                    width: Math.max(2, Math.round(nameInput.font.pixelSize * 0.55))
                    height: nameInput.cursorRectangle.height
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

            Item {
                id: renameActions
                visible: !root.vkEnabled
                width: parent.width
                height: Math.round(PocketMetrics.bodySize * 1.5)

                Row {
                    anchors.centerIn: parent
                    spacing: PocketMetrics.spacing

                    Item {
                        width: PocketMetrics.bodySize * 1.5
                        height: PocketMetrics.bodySize * 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: (!root.buttonsZone || root.renameButtonIndex === 0) ? 0.2 : 1.0
                        Behavior on opacity {
                            enabled: EffectsManager.animationsEnabled
                            NumberAnimation { duration: EffectsManager.dur(200); easing.type: Easing.OutQuad }
                        }

                        Image {
                            id: renameLeftIcon
                            anchors.fill: parent
                            source: Qt.resolvedUrl("../assets/icons/arrow-left.svg")
                            fillMode: Image.PreserveAspectFit
                            visible: status === Image.Ready
                            sourceSize.width: width > 0 ? Math.round(width) : 128
                            sourceSize.height: height > 0 ? Math.round(height) : 128
                            layer.enabled: EffectsManager.shaderEffectsEnabled
                            layer.smooth: true
                            layer.effect: ColorOverlay { color: root.colors.border }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "←"
                            color: root.colors.border
                            visible: renameLeftIcon.status !== Image.Ready
                            font.pixelSize: PocketMetrics.bodySize
                            font.family: SettingsManager.fontFamily
                        }
                    }

                    Repeater {
                        model: root._renameActions
                        delegate: Text {
                            readonly property bool selected: root.buttonsZone && index === root.renameButtonIndex
                            anchors.verticalCenter: parent.verticalCenter
                            text: Language.t(modelData)
                            color: selected ? root.colors.accent : root.colors.muted
                            font.pixelSize: PocketMetrics.bodySize * 1.1
                            font.bold: selected
                            font.family: SettingsManager.fontFamily
                            scale: selected ? 1.1 : 1.0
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

                    Item {
                        width: PocketMetrics.bodySize * 1.5
                        height: PocketMetrics.bodySize * 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: (!root.buttonsZone || root.renameButtonIndex === root._renameActions.length - 1) ? 0.2 : 1.0
                        Behavior on opacity {
                            enabled: EffectsManager.animationsEnabled
                            NumberAnimation { duration: EffectsManager.dur(200); easing.type: Easing.OutQuad }
                        }

                        Image {
                            id: renameRightIcon
                            anchors.fill: parent
                            source: Qt.resolvedUrl("../assets/icons/arrow-right.svg")
                            fillMode: Image.PreserveAspectFit
                            visible: status === Image.Ready
                            sourceSize.width: width > 0 ? Math.round(width) : 128
                            sourceSize.height: height > 0 ? Math.round(height) : 128
                            layer.enabled: EffectsManager.shaderEffectsEnabled
                            layer.smooth: true
                            layer.effect: ColorOverlay { color: root.colors.border }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "→"
                            color: root.colors.border
                            visible: renameRightIcon.status !== Image.Ready
                            font.pixelSize: PocketMetrics.bodySize
                            font.family: SettingsManager.fontFamily
                        }
                    }
                }
            }
        }

        Column {
            id: colDelete
            visible: root.mode === "confirm_delete"
            anchors.top: titleText.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.dlgPad
            anchors.leftMargin: root.dlgPad
            anchors.rightMargin: root.dlgPad
            spacing: root.dlgPad

            Text {
                width: parent.width
                text: "\"" + root.listName + "\""
                color: root.colors.fg
                font.pixelSize: PocketMetrics.bodySize * 1.05
                font.bold: true
                font.family: SettingsManager.fontFamily
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                text: Language.t("lists_delete_confirm_body")
                color: root.colors.muted
                font.pixelSize: PocketMetrics.bodySize * 0.85
                font.family: SettingsManager.fontFamily
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Row {
                width: parent.width
                spacing: root.dlgPad * 0.5

                Rectangle {
                    id: yesBtn
                    readonly property bool selected: root.deleteIndex === 0
                    width: (parent.width - parent.spacing) / 2
                    height: root.dlgBtnH
                    color: selected ? Qt.rgba(1.0, 0.42, 0.42, 0.18) : root.colors.bg
                    border.color: "#ff6b6b"
                    border.width: 1
                    radius: EffectsManager.r(4)
                    opacity: selected ? 1.0 : 0.6

                    Text {
                        anchors.centerIn: parent
                        text: Language.t("lists_delete_yes")
                        color: "#ff6b6b"
                        font.pixelSize: PocketMetrics.bodySize * 0.9
                        font.bold: true
                        font.family: SettingsManager.fontFamily
                    }
                }

                Rectangle {
                    id: keepBtn
                    readonly property bool selected: root.deleteIndex === 1
                    width: (parent.width - parent.spacing) / 2
                    height: root.dlgBtnH
                    color: selected ? Qt.rgba(1, 1, 1, 0.06) : root.colors.bg
                    border.color: selected ? root.colors.accent : root.colors.border
                    border.width: 1
                    radius: EffectsManager.r(4)
                    opacity: selected ? 1.0 : 0.6

                    Text {
                        anchors.centerIn: parent
                        text: Language.t("lists_delete_no")
                        color: keepBtn.selected ? root.colors.accent : root.colors.fg
                        font.pixelSize: PocketMetrics.bodySize * 0.9
                        font.bold: keepBtn.selected
                        font.family: SettingsManager.fontFamily
                    }
                }
            }
        }
    }

    VirtualKeyboard {
        id: vk
        anchors.fill: parent
        visible: root.vkShown
        active: root.vkActive
        target: nameInput
        showSearchButton: true
        showHideButton: false
        bottomGap: root.dlgVkGap
        submitLabel: "OK"
        submitEnabled: nameInput.text.trim() !== ""

        onSubmitted: root._saveRename()

        onCanceled: root._cancelRename()
    }

    Keys.onPressed: {
        if (root.vkActive) return;

        if (root.mode === "menu") {
            if (event.key === Qt.Key_Up) {
                event.accepted = true; root._moveAction(-1); return;
            }
            if (event.key === Qt.Key_Down) {
                event.accepted = true; root._moveAction(1); return;
            }
            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true; root._activate(); return;
            }
            if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                event.accepted = true; SoundEngine.back(); root.close(); return;
            }
        } else if (root.buttonsZone) {
            if (event.key === Qt.Key_Left) {
                event.accepted = true; root._moveRenameButton(-1); return;
            }
            if (event.key === Qt.Key_Right) {
                event.accepted = true; root._moveRenameButton(1); return;
            }
            if (event.key === Qt.Key_Up) {
                event.accepted = true; root._focusInput(false); SoundEngine.scroll(); return;
            }
            if (event.key === Qt.Key_Down) {
                event.accepted = true; return;
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true; root._activateRenameButton(); return;
            }
            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true; root._activateRenameButton(); return;
            }
            if (event.key === Qt.Key_Escape) {
                event.accepted = true; root._cancelRename(); return;
            }
            if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                event.accepted = true; root._cancelRename(); return;
            }
        } else if (root.mode === "confirm_delete") {
            if (event.key === Qt.Key_Left) {
                event.accepted = true; root._moveDelete(-1); return;
            }
            if (event.key === Qt.Key_Right) {
                event.accepted = true; root._moveDelete(1); return;
            }
            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true; root._activateDelete(); return;
            }
            if (api.keys.isCancel(event) && !event.isAutoRepeat) {
                event.accepted = true; SoundEngine.back();
                root._backToMenu(1); return;
            }
        }
    }
}