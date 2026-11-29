// Aethon
// Copyright (C) 2026 Gonzalo Abbate
//
// Licensed under Creative Commons
// Attribution-NonCommercial-ShareAlike 4.0 International.
//
// https://creativecommons.org/licenses/by-nc-sa/4.0/
pragma Singleton
import QtQuick 2.15

QtObject {
    id: root

    readonly property string memoryKey: "aethon.userLists"
    readonly property int schemaVersion: 1
    readonly property int maxLists: 50
    readonly property int maxNameLength: 40
    readonly property var builtinIds: ["backlog", "wishlist", "playing", "completed"]

    signal listChanged(string listId)
    signal listAdded(string listId)
    signal listRemoved(string listId)

    property var _lists: []
    property var _index: ({})
    property var _gameIndex: ({})
    property var _gameById: ({})

    readonly property int count: root._lists.length
    readonly property var lists: root._lists

    function isListVisible(listId) {
        switch (listId) {
            case "backlog":   return SettingsManager.showListBacklog;
            case "wishlist":  return SettingsManager.showListWishlist;
            case "playing":   return SettingsManager.showListPlaying;
            case "completed": return SettingsManager.showListCompleted;
            default:          return true;
        }
    }

    readonly property var visibleLists: root._lists.filter(function(l) {
        return root.isListVisible(l.id);
    })

    function gameId(game) {
        if (!game) return "";
        try {
            if (game.files && game.files.count > 0) {
                var f = game.files.get(0);
                if (f && f.path) return "path:" + f.path;
            }
            if (game.extra && game.extra.id !== undefined
                && game.extra.id !== null && game.extra.id !== "") {
                return "extra:" + String(game.extra.id);
                }
                var sn = GameUtils.getSystemShortName(game);
            return "title:" + sn + "::" + (game.title || "");
        } catch (e) {
            return "title::" + (game ? game.title : "");
        }
    }

    function _snapshotFor(game) {
        if (!game) return null;
        var systems = [];
        try {
            if (game.collections && game.collections.count > 0) {
                for (var i = 0; i < game.collections.count; i++) {
                    var c = game.collections.get(i);
                    if (c && c.name) systems.push(c.name);
                }
            }
        } catch (e) {}
        return {
            id: root.gameId(game),
            title: game.title || "",
            shortName: GameUtils.getSystemShortName(game),
            developer: game.developer || "",
            releaseYear: game.releaseYear || 0,
            systemCollections: systems,
            addedAt: Date.now()
        };
    }

    function _defaultLists() {
        var now = Date.now();
        return [
            { id: "backlog", name: "BACKLOG", builtin: true, addedAt: now + 0, games: [] },
            { id: "wishlist", name: "WISHLIST", builtin: true, addedAt: now + 1, games: [] },
            { id: "playing", name: "PLAYING", builtin: true, addedAt: now + 2, games: [] },
            { id: "completed", name: "COMPLETED", builtin: true, addedAt: now + 3, games: [] }
        ];
    }

    function _rebuild() {
        var idx = {}, gi = {};
        for (var i = 0; i < root._lists.length; i++) {
            var l = root._lists[i];
            idx[l.id] = l;
            gi[l.id] = {};
            if (l.games) {
                for (var j = 0; j < l.games.length; j++)
                    gi[l.id][l.games[j].id] = true;
            }
        }
        root._index = idx;
        root._gameIndex = gi;
    }

    function _rebuildGameIndex() {
        var byId = {};
        try {
            var all = api.allGames.toVarArray();
            for (var i = 0; i < all.length; i++) byId[root.gameId(all[i])] = all[i];
        } catch (e) {
            console.log("[UserLists] game index error: " + e);
        }
        root._gameById = byId;
    }

    function load() {
        var data = null;
        try { data = api.memory.get(root.memoryKey); } catch (e) {}
        if (!data || !data.lists || data.lists.length === 0) {
            root._lists = root._defaultLists();
            root._rebuild();
            root._rebuildGameIndex();
            root.save();
            return;
        }

        root._lists = data.lists;
        root._rebuild();
        root._rebuildGameIndex();
    }

    function save() {
        try {
            api.memory.set(root.memoryKey, {
                version: root.schemaVersion,
                lists: root._lists
            });
        } catch (e) {
            console.log("[UserLists] save error: " + e);
        }
    }

    function getList(listId) { return root._index[listId] || null; }
    function isBuiltin(listId) { var l = root.getList(listId); return l ? l.builtin === true : false; }

    function countInList(listId) {
        var l = root.getList(listId);
        return l && l.games ? l.games.length : 0;
    }

    function isInList(listId, game) {
        var gi = root._gameIndex[listId];
        return gi ? gi[root.gameId(game)] === true : false;
    }

    function listsContaining(game) {
        var gid = root.gameId(game), out = [];
        for (var i = 0; i < root._lists.length; i++) {
            var gi = root._gameIndex[root._lists[i].id];
            if (gi && gi[gid]) out.push(root._lists[i].id);
        }
        return out;
    }

    function cleanName(name) {
        var clean = String(name || "").trim().replace(/\s+/g, " ");
        if (clean.length > root.maxNameLength) clean = clean.substring(0, root.maxNameLength).trim();
        return clean;
    }

    function _nameKey(name) {
        return root.cleanName(name).toLowerCase();
    }

    function nameExists(name, excludeId) {
        var key = root._nameKey(name);
        if (key === "") return false;
        for (var i = 0; i < root._lists.length; i++) {
            var l = root._lists[i];
            if (excludeId && l.id === excludeId) continue;
            if (root._nameKey(l.name) === key) return true;
        }
        return false;
    }

    function validateName(name, excludeId) {
        var clean = root.cleanName(name);
        if (clean === "") return "empty";
        if (!excludeId && root._lists.length >= root.maxLists) return "limit";
        if (root.nameExists(clean, excludeId || "")) return "duplicate";
        return "";
    }

    function addList(name) {
        var clean = root.cleanName(name);
        if (root.validateName(clean, "") !== "") return null;

        var base = "u_" + Date.now().toString(36);
        var id = base, n = 1;
        while (root._index[id]) { id = base + "_" + n++; }

        var list = { id: id, name: clean, builtin: false, addedAt: Date.now(), games: [] };
        root._lists = root._lists.concat([list]);
        root._rebuild();
        root.save();
        root.listAdded(id);
        return id;
    }

    function renameList(listId, newName) {
        var list = root.getList(listId);
        if (!list) return false;
        if (list.builtin === true) return false;
        var clean = root.cleanName(newName);
        if (clean === "" || clean === list.name) return false;
        if (root.validateName(clean, listId) !== "") return false;
        list.name = clean;
        root._lists = root._lists.slice();
        root.save();
        root.listChanged(listId);
        return true;
    }

    function removeList(listId) {
        var target = root.getList(listId);
        if (!target) return false;
        if (target.builtin === true) return false;
        root._lists = root._lists.filter(function(l) { return l.id !== listId; });
        root._rebuild();
        root.save();
        root.listRemoved(listId);
        return true;
    }

    function addGame(listId, game) {
        var list = root.getList(listId);
        if (!list || !game) return false;
        if (root.isInList(listId, game)) return false;
        var snap = root._snapshotFor(game);
        if (!snap) return false;
        list.games = [snap].concat(list.games || []);
        root._lists = root._lists.slice();
        root._rebuild();
        root.save();
        root.listChanged(listId);
        return true;
    }

    function removeGame(listId, game) {
        var list = root.getList(listId);
        if (!list || !game) return false;
        var gid = root.gameId(game);
        var before = (list.games || []).length;
        list.games = (list.games || []).filter(function(g) { return g.id !== gid; });
        if (list.games.length === before) return false;
        root._lists = root._lists.slice();
        root._rebuild();
        root.save();
        root.listChanged(listId);
        return true;
    }

    function toggle(listId, game) {
        if (root.isInList(listId, game)) {
            root.removeGame(listId, game);
            return false;
        }
        root.addGame(listId, game);
        return true;
    }

    function resolvedGames(listId) {
        var list = root.getList(listId);
        if (!list) return [];
        var out = [];
        for (var j = 0; j < list.games.length; j++) {
            var snap = list.games[j];
            var g = root._gameById[snap.id] || null;
            out.push({ game: g, snapshot: snap, orphan: !g });
        }
        return out;
    }

    function orphanCount(listId) {
        var r = root.resolvedGames(listId);
        var n = 0;
        for (var i = 0; i < r.length; i++) if (r[i].orphan) n++;
        return n;
    }

    function pruneOrphans(listId) {
        var list = root.getList(listId);
        if (!list) return 0;
        var before = list.games.length;
        list.games = list.games.filter(function(g) { return root._gameById[g.id] !== undefined; });
        var removed = before - list.games.length;
        if (removed > 0) {
            root._lists = root._lists.slice();
            root._rebuild();
            root.save();
            root.listChanged(listId);
        }
        return removed;
    }

    Component.onCompleted: root.load()
}
