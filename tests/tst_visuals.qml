import QtQuick
import QtTest
import "../services/visuals.js" as V

TestCase {
    name: "Visuals"
    function test_tintMiddayClear() { compare(V.tint(12.5).a, 0) }
    function test_tintNightBlue() { const t = V.tint(1); verify(t.a > 0.15 && t.b > t.r) }
    function test_tintSunsetWarm() { const t = V.tint(19); verify(t.a > 0.05 && t.r > t.b) }
    function test_tintSunriseWarm() { const t = V.tint(6.5); verify(t.a > 0.05 && t.r > t.b) }
    function test_tintContinuous() {
        for (let h = 0; h < 24; h += 0.25) {
            const a = V.tint(h), b = V.tint((h + 0.25) % 24);
            verify(Math.abs(a.a - b.a) < 0.05, "jump at " + h);
        }
    }
    function test_searchUrlSfw() {
        const u = V.searchUrl({ q: "snow mountains", sorting: "toplist", page: 2, key: "", sketchy: true, nsfw: true });
        compare(u, "https://wallhaven.cc/api/v1/search?categories=111&purity=100&sorting=toplist&page=2&q=snow%20mountains");
    }
    function test_searchUrlKey() {
        const u = V.searchUrl({ q: "", sorting: "random", page: 1, key: "abc&x", sketchy: true, nsfw: false });
        verify(u.indexOf("purity=110") > 0);
        verify(u.indexOf("apikey=abc%26x") > 0);
        verify(u.indexOf("sorting=random") > 0);
        verify(u.indexOf("&q=") < 0);
    }
    function test_searchUrlBadSorting() { verify(V.searchUrl({ sorting: "x;rm", page: "a" }).indexOf("sorting=toplist&page=1") > 0) }
    function test_parse() {
        const j = { data: [
            { id: "abc123", path: "https://w.wallhaven.cc/full/ab/wallhaven-abc123.jpg", thumbs: { large: "https://th.wallhaven.cc/lg/ab/abc123.jpg" }, resolution: "3840x2160", file_type: "image/jpeg" },
            { id: "evil", path: "https://evil.example/x.jpg", thumbs: { large: "https://th.wallhaven.cc/lg/x.jpg" }, resolution: "1x1", file_type: "image/jpeg" },
            { id: "a/../b", path: "https://w.wallhaven.cc/full/a.png", thumbs: { large: "https://th.wallhaven.cc/lg/a.png" }, resolution: "1x1", file_type: "image/png" },
            { id: "zz9", path: "https://w.wallhaven.cc/full/zz/wallhaven-zz9.png", thumbs: { large: "https://th.wallhaven.cc/lg/zz/zz9.jpg" }, resolution: "2560x1440", file_type: "image/png" }
        ] };
        const r = V.parseResults(j);
        compare(r.map(x => x.id), ["abc123", "zz9"]);
        compare(r[1].ext, "png"); compare(r[0].res, "3840x2160");
        compare(V.fileName(r[0]), "wallhaven-abc123.jpg");
        compare(V.parseResults(null), []); compare(V.parseResults({ error: "x" }), []);
    }
    function test_trayKey() {
        compare(V.trayKey({ id: "chrome_status_icon_1", title: "Discord" }), "chrome_status_icon_1|Discord");
        verify(V.trayKey({ id: "chrome_status_icon_1", title: "Slack" }) !== V.trayKey({ id: "chrome_status_icon_1", title: "Discord" }));
        compare(V.trayKey({ id: "steam", title: "" }), "steam");
    }
}
