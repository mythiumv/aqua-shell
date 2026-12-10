.pragma library

// One `cliphist list` line: "<id>\t<preview>"; images look like "[[ binary data 12 KiB png 800x600 ]]"
function parse(line) {
    const tab = line.indexOf("\t");
    const preview = tab < 0 ? "" : line.slice(tab + 1);
    const img = preview.match(/^\[\[ binary data .*? (\w+ \d+x\d+) \]\]$/);
    return { line: line, id: tab < 0 ? line : line.slice(0, tab), preview: preview, image: !!img, meta: img ? img[1] : "" };
}

// wtype args for "paste": terminals take Ctrl+Shift+V (Ctrl+V is quoted-insert there)
const TERMINALS = ["kitty", "foot", "alacritty", "org.wezfurlong.wezterm", "com.mitchellh.ghostty", "org.kde.konsole", "konsole"];
function pasteKeys(appId) {
    return TERMINALS.includes(String(appId).toLowerCase())
        ? ["-M", "ctrl", "-M", "shift", "v", "-m", "shift", "-m", "ctrl"]
        : ["-M", "ctrl", "v", "-m", "ctrl"];
}
