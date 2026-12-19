.pragma library

function isValidName(value) {
  return typeof value === "string" &&
    /^[A-Za-z0-9._-]{1,64}$/.test(value);
}

function parseSnapshot(line) {
  if (typeof line !== "string") {
    return null;
  }
  try {
    const data = JSON.parse(line);
    if (!data || typeof data !== "object" || Array.isArray(data) ||
        data.event !== "windows" || !Array.isArray(data.data)) {
      return null;
    }
    const windows = [];
    for (const item of data.data) {
      if (!item || typeof item !== "object" ||
          typeof item.id !== "string") {
        continue;
      }
      windows.push({
        id: item.id,
        appId: typeof item.app_id === "string" ? item.app_id : "",
        title: typeof item.title === "string" ? item.title : "",
        scratchpad: typeof item.scratchpad === "string" ? item.scratchpad : "",
        visible: item.visible === true
      });
    }
    return windows;
  } catch (_) {
    return null;
  }
}

function listScratchpads(windows) {
  const groups = {};
  for (const window of Array.isArray(windows) ? windows : []) {
    if (!window || typeof window !== "object" ||
        !isValidName(window.scratchpad)) {
      continue;
    }
    if (!groups[window.scratchpad]) {
      groups[window.scratchpad] = [];
    }
    groups[window.scratchpad].push(window);
  }
  const list = [];
  for (const name of Object.keys(groups)) {
    const entries = groups[name];
    const visibleEntry = entries.find(entry => entry.visible);
    const first = visibleEntry || entries[0];
    list.push({
      name: name,
      windows: entries,
      visible: entries.some(entry => entry.visible),
      title: typeof first.title === "string" ? first.title : "",
      extra: Math.max(0, entries.length - 1)
    });
  }
  list.sort((a, b) => {
    return a.name.toLowerCase().localeCompare(b.name.toLowerCase());
  });
  return list;
}

function barText(list) {
  return Array.isArray(list) && list.length > 0 ? String(list.length) : "";
}

function describe(list, available) {
  if (available === false) {
    return "Umbriel unavailable";
  }
  if (!Array.isArray(list) || list.length === 0) {
    return "No scratchpads";
  }
  const visibleCount = list.filter(entry => entry && entry.visible).length;
  return "Scratchpads: " + list.length + " (" + visibleCount + " visible)";
}

function tooltipRows(list) {
  const rows = [];
  for (const entry of Array.isArray(list) ? list : []) {
    if (!entry) continue;
    rows.push({
      label: typeof entry.name === "string" ? entry.name : "",
      value: entry.visible ? "Visible" : "Hidden"
    });
  }
  return rows;
}

function rowSubtitle(entry) {
  let title = entry && typeof entry.title === "string" ? entry.title : "";
  if (title.length > 80) {
    title = title.slice(0, 80) + "…";
  }
  const extra = entry && typeof entry.extra === "number" && entry.extra > 0
    ? entry.extra
    : 0;
  return extra > 0 ? title + " · +" + extra + " more" : title;
}

function appIconCandidates(appId, title, scratchpadName, home) {
  const candidates = [];
  const add = value => {
    if (typeof value === "string" && value !== "" &&
        candidates.indexOf(value) === -1) {
      candidates.push(value);
    }
  };
  const text = [appId, title, scratchpadName]
    .filter(value => typeof value === "string")
    .join(" ")
    .toLowerCase();
  const pwaNames = [];
  if (text.indexOf("whatsapp") !== -1) pwaNames.push("WhatsApp Web");
  if (text.indexOf("youtube") !== -1) pwaNames.push("YouTube");
  if (text.indexOf("youtube music") !== -1) pwaNames.unshift("YouTube Music");
  if (text.indexOf("studio youtube") !== -1) pwaNames.unshift("Studio YouTube");
  if (typeof scratchpadName === "string") {
    if (scratchpadName.toLowerCase() === "discord") pwaNames.push("discord");
    if (scratchpadName.toLowerCase() === "spotify") pwaNames.push("spotify-launcher");
    if (scratchpadName.toLowerCase() === "obsidian") pwaNames.push("obsidian");
  }
  const base = typeof home === "string" && home !== ""
    ? home.replace(/\/$/, "")
    : "";
  for (const name of pwaNames) {
    if (name === "discord" || name === "spotify") {
      add(name);
      continue;
    }
    if (base !== "") {
      add(base + "/.local/share/applications/icons/" + name + ".png");
    }
  }
  add(typeof appId === "string" ? appId : "");
  add(typeof title === "string" ? title : "");
  add(typeof scratchpadName === "string" ? scratchpadName : "");
  return candidates;
}
