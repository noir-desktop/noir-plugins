.pragma library

// Pure helpers for the notes card and panel. The adapter owns search
// and sorting; ageLabel only renders an updatedMs timestamp.
var DOT_COLORS = ["primary", "warning", "destructive", "mutedForeground"];
var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

function noteRows(snapshot) {
    if (!snapshot || !Array.isArray(snapshot.notes)) {
        return [];
    }
    return snapshot.notes;
}

function ageLabel(updatedMs, nowMs) {
    var diff = nowMs - updatedMs;
    if (!(diff >= 0)) {
        return "now";
    }
    if (diff < 60000) {
        return "now";
    }
    if (diff < 3600000) {
        return Math.floor(diff / 60000) + "m";
    }
    if (diff < 86400000) {
        return Math.floor(diff / 3600000) + "h";
    }
    if (diff < 7 * 86400000) {
        return Math.floor(diff / 86400000) + "d";
    }
    var updated = new Date(updatedMs);
    var now = new Date(nowMs);
    var label = updated.getDate() + " " + MONTHS[updated.getMonth()];
    if (updated.getFullYear() !== now.getFullYear()) {
        label += " " + updated.getFullYear();
    }
    return label;
}

function dotColor(index) {
    return DOT_COLORS[((index % DOT_COLORS.length) + DOT_COLORS.length) % DOT_COLORS.length];
}
