import QtQuick
import QtTest
import "../lib/tasks.js" as TasksLogic

// Unit tests for pure tasks helpers (no compositor needed).
TestCase {
  name: "TasksLogic"

  function test_parse_add_text() {
    var parsed = TasksLogic.parseAddText("Buy milk #errands");
    compare(parsed.title, "Buy milk");
    compare(parsed.listName, "errands");
    var onlyTag = TasksLogic.parseAddText("#errands");
    compare(onlyTag.title, "");
    compare(onlyTag.listName, "errands");
    var middle = TasksLogic.parseAddText("Buy #milk #errands");
    compare(middle.title, "Buy #milk");
    compare(middle.listName, "errands");
    var plain = TasksLogic.parseAddText("Buy milk");
    compare(plain.title, "Buy milk");
    compare(plain.listName, null);
    var longTag = TasksLogic.parseAddText("note #" + "x".repeat(33));
    compare(longTag.title, "note #" + "x".repeat(33));
    compare(longTag.listName, null);
    var empty = TasksLogic.parseAddText("   ");
    compare(empty.title, "");
    compare(empty.listName, null);
  }

  function test_visible_tasks_filters_and_splits() {
    var snapshot = { tasks: [
      { id: 1, title: "a", listId: 1, done: false },
      { id: 2, title: "b", listId: 2, done: false },
      { id: 3, title: "c", listId: 2, done: true }
    ] };
    var all = TasksLogic.visibleTasks(snapshot, null);
    compare(all.open.length, 2);
    compare(all.done.length, 1);
    var filtered = TasksLogic.visibleTasks(snapshot, 2);
    compare(filtered.open.length, 1);
    compare(filtered.done.length, 1);
    compare(TasksLogic.visibleTasks(null, null).open.length, 0);
    compare(TasksLogic.visibleTasks({ tasks: [] }, 7).done.length, 0);
  }

  function test_chip_label_and_dots() {
    compare(TasksLogic.chipLabel({ name: "Errands", open: 3 }), "Errands 3");
    compare(TasksLogic.listName([{ id: 1, name: "Inbox" }], 1), "Inbox");
    compare(TasksLogic.listName([{ id: 1, name: "Inbox" }], 9), "");
    compare(TasksLogic.dotColor(0), "primary");
    compare(TasksLogic.dotColor(3), "mutedForeground");
    compare(TasksLogic.dotColor(4), "primary");
  }
}
