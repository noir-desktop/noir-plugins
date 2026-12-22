.pragma library

// Pure helpers for the tasks card and panel. The adapter owns the
// #list rule; parseAddText only previews the target list while typing.
var LIST_DOT_COLORS = ["primary", "warning", "destructive", "mutedForeground"];

function cleanText(text) {
    if (typeof text !== "string") {
        return "";
    }
    var out = "";
    for (var i = 0; i < text.length; i++) {
        var code = text.charCodeAt(i);
        if (code >= 32 && code !== 127) {
            out += text[i];
        }
    }
    return out.trim();
}

function parseAddText(text) {
    var cleaned = cleanText(text);
    var parts = cleaned.split(/\s+/).filter(function (part) { return part !== ""; });
    if (parts.length === 0) {
        return { title: "", listName: null };
    }
    var last = parts[parts.length - 1];
    if (/^#[A-Za-z0-9_-]{1,32}$/.test(last)) {
        return { title: parts.slice(0, -1).join(" ").trim(), listName: last.slice(1) };
    }
    return { title: cleaned, listName: null };
}

function selectedListId(lists, selected) {
    if (selected === "all" || selected === undefined || selected === null) {
        return null;
    }
    for (var i = 0; i < lists.length; i++) {
        if (lists[i].id === selected) {
            return selected;
        }
    }
    return null;
}

function visibleTasks(snapshot, listId) {
    var rows = snapshot && Array.isArray(snapshot.tasks) ? snapshot.tasks : [];
    var open = [];
    var done = [];
    for (var i = 0; i < rows.length; i++) {
        var task = rows[i];
        if (listId !== null && listId !== undefined && task.listId !== listId) {
            continue;
        }
        if (task.done) {
            done.push(task);
        } else {
            open.push(task);
        }
    }
    return { open: open, done: done };
}

function listName(lists, listId) {
    for (var i = 0; i < lists.length; i++) {
        if (lists[i].id === listId) {
            return lists[i].name;
        }
    }
    return "";
}

function chipLabel(list) {
    return list.name + " " + list.open;
}

function dotColor(index) {
    return LIST_DOT_COLORS[((index % LIST_DOT_COLORS.length) + LIST_DOT_COLORS.length) % LIST_DOT_COLORS.length];
}
