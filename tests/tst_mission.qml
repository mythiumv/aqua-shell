import QtQuick
import QtTest
import "../services/mission.js" as M

TestCase {
    name: "Mission"
    function inside(r, W, H) { return r.x >= -0.01 && r.y >= -0.01 && r.x + r.w <= W + 0.01 && r.y + r.h <= H + 0.01 }
    function overlap(a, b) { return a.x < b.x + b.w - 0.01 && b.x < a.x + a.w - 0.01 && a.y < b.y + b.h - 0.01 && b.y < a.y + a.h - 0.01 }

    function test_empty() { compare(M.grid([], 1000, 600, 20), []) }
    function test_oneWindowNotScaledUp() {
        const r = M.grid([{ w: 400, h: 300 }], 1600, 900, 20);
        compare(r.length, 1); compare(r[0].w, 400); compare(r[0].h, 300);
        compare(r[0].x, 600); compare(r[0].y, 300);   // centred
    }
    function test_oneBigWindowFits() {
        const r = M.grid([{ w: 1920, h: 1080 }], 1600, 800, 20)[0];
        verify(inside(r, 1600, 800)); fuzzyCompare(r.w / r.h, 1920 / 1080, 0.01);
    }
    function test_manyNoOverlapInside() {
        const s = []; for (let i = 0; i < 20; i++) s.push({ w: 800 + i * 30, h: 600 - i * 10 });
        const r = M.grid(s, 1700, 850, 24);
        compare(r.length, 20);
        for (let i = 0; i < 20; i++) {
            verify(inside(r[i], 1700, 850), "inside " + i);
            fuzzyCompare(r[i].w / r[i].h, s[i].w / s[i].h, 0.01);
            for (let j = i + 1; j < 20; j++) verify(!overlap(r[i], r[j]), "overlap " + i + "," + j);
        }
    }
    function test_twoSideBySide() {
        const r = M.grid([{ w: 1920, h: 1080 }, { w: 1920, h: 1080 }], 1700, 850, 24);
        compare(r[0].y, r[1].y);   // wide area → one row
        verify(r[0].x < r[1].x);
    }
    function test_badSizes() {
        const r = M.grid([{ w: 0, h: 0 }, { w: NaN, h: 5 }], 1000, 600, 20);
        compare(r.length, 2); verify(r[0].w > 0 && r[1].h > 0);
    }
    function test_fileKind() {
        compare(M.fileKind("a.PNG"), "image"); compare(M.fileKind("clip.mp4"), "video");
        compare(M.fileKind("song.flac"), "audio"); compare(M.fileKind("x.pdf"), "pdf");
        compare(M.fileKind("x.tar.zst"), "archive"); compare(M.fileKind("notes.md"), "text");
        compare(M.fileKind("Makefile"), "file"); compare(M.kindIcon("pdf"), "file:///usr/share/icons/Adwaita/scalable/mimetypes/x-office-document.svg");
        compare(M.kindIcon("nope"), "file:///usr/share/icons/Adwaita/scalable/mimetypes/text-x-generic.svg");
    }
    function test_parseRecent() {
        const t = "1700000000.5 /h/Downloads/old.txt\0" + "1800000000.1 /h/Downloads/new file \"q\".png\0"
                + "1750000000 /h/Downloads/.hidden\0" + "1760000000 /h/Downloads/line\nbreak.zip\0";
        const r = M.parseRecent(t);
        compare(r.map(f => f.name), ["new file \"q\".png", "line\nbreak.zip", "old.txt"]);
        compare(r[0].path, "/h/Downloads/new file \"q\".png");
        compare(M.parseRecent(""), []);
        let many = ""; for (let i = 0; i < 30; i++) many += i + " /d/f" + i + "\0";
        compare(M.parseRecent(many).length, 12);
    }
}
