import QtQuick
import QtTest
import "../lib/notes.js" as NotesLogic

// Unit tests for pure notes helpers (no compositor needed).
TestCase {
  name: "NotesLogic"

  function test_age_label_units() {
    const now = Date.parse("2026-12-22T12:00:00");
    compare(NotesLogic.ageLabel(now, now), "now");
    compare(NotesLogic.ageLabel(now - 59000, now), "now");
    compare(NotesLogic.ageLabel(now - 60000, now), "1m");
    compare(NotesLogic.ageLabel(now - 8 * 60000, now), "8m");
    compare(NotesLogic.ageLabel(now - 3600000, now), "1h");
    compare(NotesLogic.ageLabel(now - 5 * 3600000, now), "5h");
    compare(NotesLogic.ageLabel(now - 86400000, now), "1d");
    compare(NotesLogic.ageLabel(now - 3 * 86400000, now), "3d");
    compare(NotesLogic.ageLabel(now + 60000, now), "now");
  }

  function test_age_label_dates() {
    const now = Date.parse("2026-12-22T12:00:00");
    const sameYear = new Date(2026, 11 - 1, 3, 10, 0, 0).getTime();
    compare(NotesLogic.ageLabel(now - 19 * 86400000, now), "3 Dec");
    compare(NotesLogic.ageLabel(sameYear, now), "3 Nov");
    const otherYear = new Date(2025, 11 - 1, 3, 10, 0, 0).getTime();
    compare(NotesLogic.ageLabel(otherYear, now), "3 Nov 2025");
  }

  function test_note_rows() {
    compare(NotesLogic.noteRows(null), []);
    compare(NotesLogic.noteRows({}), []);
    const rows = [{ id: 1 }, { id: 2 }];
    compare(NotesLogic.noteRows({ notes: rows }), rows);
  }

  function test_dot_colors_cycle() {
    compare(NotesLogic.dotColor(0), "primary");
    compare(NotesLogic.dotColor(3), "mutedForeground");
    compare(NotesLogic.dotColor(4), "primary");
  }
}
