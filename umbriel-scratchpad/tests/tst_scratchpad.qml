import QtQuick
import QtTest
import "../lib/scratchpad.js" as Scratchpad

TestCase {
  name: "UmbrielScratchpad"

  function test_parse_snapshot() {
    const line = JSON.stringify({event:"windows", data:[
      {id:"1", app_id:"org.whatsapp", title:"Chat", scratchpad:"whatsapp", visible:true},
      {id:"2", scratchpad:"spotify"}
    ]});
    const windows = Scratchpad.parseSnapshot(line);
    compare(windows.length, 2);
    compare(windows[0].appId, "org.whatsapp");
    compare(windows[0].visible, true);
    compare(windows[1].title, "");
    verify(Scratchpad.parseSnapshot("bad") === null);
    verify(Scratchpad.parseSnapshot(JSON.stringify({event:"workspaces",data:[]})) === null);
  }

  function test_real_window_snapshot_lists_apps() {
    const snapshot = JSON.stringify({
      event:"windows",
      data:[
        {id:"1",app_id:"discord",title:"Discord",scratchpad:"discord",visible:false},
        {id:"2",app_id:"Spotify",title:"Spotify",scratchpad:"spotify",visible:false},
        {id:"3",app_id:"chrome-whatsapp",title:"WhatsApp",scratchpad:"whatsapp",visible:false}
      ]
    });
    const list = Scratchpad.listScratchpads(Scratchpad.parseSnapshot(snapshot));
    compare(list.map(entry => entry.name).join(","), "discord,spotify,whatsapp");
  }

  function test_list_scratchpads_visible_first_and_sorted() {
    const windows = [
      {id:"1",appId:"",title:"First",scratchpad:"zeta",visible:false},
      {id:"2",appId:"",title:"Spotify",scratchpad:"spotify",visible:true},
      {id:"3",appId:"",title:"Second",scratchpad:"zeta",visible:true},
      {id:"4",appId:"",title:"Normal",scratchpad:"",visible:true},
      {id:"5",appId:"",title:"Bad",scratchpad:"bad name",visible:true}
    ];
    const list = Scratchpad.listScratchpads(windows);
    compare(list.length, 2);
    compare(list[0].name, "spotify");
    compare(list[1].name, "zeta");
    compare(list[1].extra, 1);
  }

  function test_visible_state_does_not_reorder() {
    const windows = [
      {id:"1", appId:"", title:"Zeta", scratchpad:"zeta", visible:false},
      {id:"2", appId:"", title:"Alpha", scratchpad:"alpha", visible:false}
    ];
    compare(Scratchpad.listScratchpads(windows).map(entry => entry.name).join(","), "alpha,zeta");
    windows[0].visible = true;
    compare(Scratchpad.listScratchpads(windows).map(entry => entry.name).join(","), "alpha,zeta");
  }

  function test_expand_in_bar_defaults_to_expanded() {
    verify(Scratchpad.shouldExpandBar({}));
    verify(Scratchpad.shouldExpandBar(undefined));
    verify(Scratchpad.shouldExpandBar({expand_in_bar: true}));
    verify(!Scratchpad.shouldExpandBar({expand_in_bar: false}));
  }

  function test_name_and_bar_text() {
    verify(Scratchpad.isValidName("whatsapp"));
    verify(Scratchpad.isValidName("youtube-music"));
    verify(!Scratchpad.isValidName(""));
    verify(!Scratchpad.isValidName("bad name"));
    compare(Scratchpad.barText([{name:"spotify"}]), "1");
  }

  function test_describe_and_tooltips() {
    const list = [{name:"spotify",visible:true},{name:"whatsapp",visible:false}];
    compare(Scratchpad.describe(list, false), "Umbriel unavailable");
    compare(Scratchpad.describe([], true), "No scratchpads");
    compare(Scratchpad.describe(list, true), "Scratchpads: 2 (1 visible)");
    compare(Scratchpad.tooltipRows(list)[0].value, "Visible");
  }

  function test_row_subtitle_truncates() {
    compare(Scratchpad.rowSubtitle({title:"Music",extra:2}), "Music · +2 more");
    compare(Scratchpad.rowSubtitle({title:"x".repeat(100),extra:0}).length, 81);
  }

  function test_app_icon_candidates_include_pwa_paths() {
    const candidates = Scratchpad.appIconCandidates(
      "chrome-web.whatsapp.com__-Default",
      "web.whatsapp.com",
      "whatsapp",
      "/tmp/test"
    );
    verify(candidates.indexOf("/tmp/test/.local/share/applications/icons/WhatsApp Web.png") !== -1);
    const youtube = Scratchpad.appIconCandidates(
      "chrome-www.youtube.com__-Default",
      "(166) YouTube",
      "youtube",
      "/tmp/test"
    );
    verify(youtube.indexOf("/tmp/test/.local/share/applications/icons/YouTube.png") !== -1);
  }

  function test_native_app_icon_candidates() {
    const obsidian = Scratchpad.appIconCandidates(
      "md.obsidian.Obsidian",
      "Obsidian",
      "obsidian",
      "/tmp/test"
    );
    compare(obsidian[0], "obsidian");
    verify(obsidian.indexOf("/tmp/test/.local/share/applications/icons/obsidian.png") === -1);
    const spotify = Scratchpad.appIconCandidates(
      "Spotify",
      "Spotify",
      "spotify",
      "/tmp/test"
    );
    compare(spotify[0], "spotify-launcher");
    verify(spotify.indexOf("/tmp/test/.local/share/applications/icons/spotify-launcher.png") === -1);
  }

  function test_activate_command_opens_and_focuses_hidden_or_toggles_visible() {
    const hidden = { name: "spotify", visible: false, windows: [{ id: "win-2" }] };
    const openAction = Scratchpad.activateCommand(hidden);
    compare(openAction.command, ["umbriel", "msg", "window-focus", "win-2"]);
    compare(openAction.shouldClose, true);

    const visible = { name: "spotify", visible: true, windows: [{ id: "win-2" }] };
    const hideAction = Scratchpad.activateCommand(visible);
    compare(hideAction.command, ["umbriel", "msg", "scratchpad-toggle", "spotify"]);
    compare(hideAction.shouldClose, false);

    const noWindow = { name: "spotify", visible: false, windows: [{ id: "bad\nid" }] };
    const fallbackAction = Scratchpad.activateCommand(noWindow);
    compare(fallbackAction.command, ["umbriel", "msg", "scratchpad-toggle", "spotify"]);
    compare(fallbackAction.shouldClose, true);

    verify(Scratchpad.activateCommand({ name: "bad name", visible: false, windows: [] }) === null);
  }
}
