.pragma library

// One `cliphist list` line: "<id>\t<preview>"; images look like "[[ binary data 12 KiB png 800x600 ]]"
function parse(line) {
    const tab = line.indexOf("\t");
    const preview = tab < 0 ? "" : line.slice(tab + 1);
    const img = preview.match(/^\[\[ binary data .*? (\w+ \d+x\d+) \]\]$/);
    return { line: line, id: tab < 0 ? line : line.slice(0, tab), preview: preview, image: !!img, meta: img ? img[1] : "" };
}
